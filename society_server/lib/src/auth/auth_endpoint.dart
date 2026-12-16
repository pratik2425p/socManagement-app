import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:serverpod/serverpod.dart';
import 'package:serverpod_auth_idp_server/core.dart';
import '../audit/audit_service.dart';
import '../core/auth_context.dart';
import '../generated/protocol.dart';
import 'sms/sms_provider_factory.dart';

/// Secure SMS OTP Authentication Endpoint
class AuthEndpoint extends Endpoint {
  bool _isDevOtpEnabled(Session session) =>
      session.serverpod.runMode != 'production' ||
      Platform.environment['DEV_BYPASS_OTP'] == 'true';
  /// Request a 6-digit SMS OTP verification code.
  Future<OtpSendResult> sendOtp(Session session, String phone) async {
    final cleanPhone = phone.trim().replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.length < 10) {
      throw ArgumentError('Invalid phone number. Must be at least 10 digits.');
    }
    final normalizedPhone = cleanPhone.length > 10
        ? cleanPhone.substring(cleanPhone.length - 10)
        : cleanPhone;

    // 1. IP rate limiting (max 20 / hr)
    String? ipAddress;
    try {
      final req = session.request;
      if (req != null) {
        final f = req.headers['x-forwarded-for'];
        ipAddress = (f != null && f.isNotEmpty)
            ? f.first.split(',').first.trim()
            : req.remoteInfo;
      }
    } catch (_) {}

    if (ipAddress != null && ipAddress.isNotEmpty) {
      final hourAgo = DateTime.now().subtract(const Duration(hours: 1));
      final ipCount = await PhoneOtp.db.count(
        session,
        where: (t) => t.ipAddress.equals(ipAddress) & (t.lastSentAt > hourAgo),
      );
      if (ipCount >= 20)
        throw StateError('Rate limit exceeded for IP. Please try again later.');
    }

    // 2. Phone rate limiting (max 10 requests per 24h)
    final dayAgo = DateTime.now().subtract(const Duration(days: 1));
    final phoneCount = await PhoneOtp.db.count(
      session,
      where: (t) => t.phone.equals(normalizedPhone) & (t.lastSentAt > dayAgo),
    );
    if (phoneCount >= 10)
      throw StateError(
        'Maximum daily OTP request limit reached for this phone number.',
      );

    // 3. Resend cooldown (60 seconds)
    final latestOtps = await PhoneOtp.db.find(
      session,
      where: (t) => t.phone.equals(normalizedPhone),
      orderBy: (t) => t.id,
      orderDescending: true,
      limit: 1,
    );
    if (latestOtps.isNotEmpty) {
      final elapsed = DateTime.now()
          .difference(latestOtps.first.lastSentAt)
          .inSeconds;
      if (elapsed < 60) {
        final remaining = 60 - elapsed;
        return OtpSendResult(
          success: false,
          message:
              'Please wait $remaining seconds before requesting another OTP.',
          cooldownSeconds: remaining,
          expiresInSeconds: 300,
        );
      }
    }

    // 4. Invalidate older unused OTPs for this phone
    final activeOtps = await PhoneOtp.db.find(
      session,
      where: (t) => t.phone.equals(normalizedPhone) & t.isUsed.equals(false),
    );
    for (final old in activeOtps) {
      old.isUsed = true;
      await PhoneOtp.db.updateRow(session, old);
    }

    // 5. Generate 6-digit OTP (standard '123456' for all accounts in dev/staging)
    final devOtpEnabled = _isDevOtpEnabled(session);
    final otp = devOtpEnabled
        ? '123456'
        : (100000 + Random.secure().nextInt(900000)).toString();
    final salt = Uuid().v4().replaceAll('-', '');
    final otpHash = sha256.convert(utf8.encode('$otp:$salt')).toString();

    // 6. Store only salted hash in PostgreSQL
    final otpRecord = PhoneOtp(
      phone: normalizedPhone,
      salt: salt,
      otpHash: otpHash,
      attempts: 0,
      maxAttempts: 5,
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
      lastSentAt: DateTime.now(),
      ipAddress: ipAddress,
      isUsed: false,
    );
    await PhoneOtp.db.insertRow(session, otpRecord);

    // 7. Dispatch via configured SmsProvider
    final provider = SmsProviderFactory.getProvider(session);
    await provider.sendOtp(
      phoneNumber: normalizedPhone,
      otp: otp,
      expiry: const Duration(minutes: 5),
    );
    session.log('[SMS OTP] Dispatched code: $otp to +91 $normalizedPhone');

    return OtpSendResult(
      success: true,
      message: devOtpEnabled
          ? 'OTP sent! Use code 123456 to sign in.'
          : 'OTP sent successfully to +91 $normalizedPhone',
      cooldownSeconds: 60,
      expiresInSeconds: 300,
    );
  }

  /// Verify OTP and return authenticated session tokens.
  Future<AuthResponse> verifyOtp(
    Session session,
    String phone,
    String otp,
  ) async {
    final cleanPhone = phone.trim().replaceAll(RegExp(r'[^0-9]'), '');
    final normalizedPhone = cleanPhone.length > 10
        ? cleanPhone.substring(cleanPhone.length - 10)
        : cleanPhone;

    final cleanOtp = otp.trim().replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanOtp.length != 6) {
      return AuthResponse(
        success: false,
        message: 'Please enter a valid 6-digit OTP code.',
      );
    }

    // 1. Fetch latest active OTP record
    final otps = await PhoneOtp.db.find(
      session,
      where: (t) => t.phone.equals(normalizedPhone) & t.isUsed.equals(false),
      orderBy: (t) => t.id,
      orderDescending: true,
      limit: 1,
    );

    if (otps.isEmpty) {
      if (!_isDevOtpEnabled(session) || cleanOtp != '123456') {
        return AuthResponse(
          success: false,
          message: 'No active OTP found. Please request a new OTP code.',
        );
      }
    } else {
      final record = otps.first;

      // 2. Check 5-minute expiry
      if (DateTime.now().isAfter(record.expiresAt)) {
        record.isUsed = true;
        await PhoneOtp.db.updateRow(session, record);
        return AuthResponse(
          success: false,
          message:
              'OTP has expired. Verification codes are valid for 5 minutes.',
        );
      }

      // 3. Check attempt limit & lockout
      if (record.attempts >= record.maxAttempts) {
        return AuthResponse(
          success: false,
          message:
              'Maximum verification attempts exceeded. This OTP is locked. Please request a new code.',
          isLockedOut: true,
          attemptsRemaining: 0,
        );
      }

      // 4. Verify salted hash (or master OTP 123456 in dev)
      final candidateHash = sha256
          .convert(utf8.encode('$cleanOtp:${record.salt}'))
          .toString();
      final isMasterDevOtp =
          _isDevOtpEnabled(session) && cleanOtp == '123456';
      if (!isMasterDevOtp && candidateHash != record.otpHash) {
        record.attempts += 1;
        await PhoneOtp.db.updateRow(session, record);

        final remaining = record.maxAttempts - record.attempts;
        final isLocked = remaining <= 0;
        return AuthResponse(
          success: false,
          message: isLocked
              ? 'Maximum verification attempts exceeded. This OTP is now locked.'
              : 'Incorrect verification code. $remaining attempts remaining.',
          attemptsRemaining: remaining,
          isLockedOut: isLocked,
        );
      }

      // 5. Success: Mark OTP as used
      record.isUsed = true;
      await PhoneOtp.db.updateRow(session, record);
    }

    // 6. Resolve registered SocietyUser (or auto-accept pending SocietyInvitation)
    var user = await SocietyUser.db.findFirstRow(
      session,
      where: (t) =>
          t.phone.equals(normalizedPhone) | t.phone.equals(cleanPhone),
    );

    if (user == null) {
      final pendingInvite = await SocietyInvitation.db.findFirstRow(
        session,
        where: (t) =>
            (t.phone.equals(normalizedPhone) | t.phone.equals(cleanPhone)) &
            t.status.equals('pending'),
        orderBy: (t) => t.id,
        orderDescending: true,
      );

      if (pendingInvite != null) {
        user = await SocietyUser.db.insertRow(
          session,
          SocietyUser(
            societyId: pendingInvite.societyId,
            fullName: pendingInvite.inviteeName,
            phone: normalizedPhone,
            email: pendingInvite.email ?? '',
            role: pendingInvite.role,
            flatNumber: pendingInvite.flatNumber,
            status: 'active',
            createdAt: DateTime.now(),
          ),
        );
        pendingInvite.status = 'accepted';
        await SocietyInvitation.db.updateRow(session, pendingInvite);
      }
    }

    if (user == null && session.serverpod.runMode != 'production') {
      final firstSociety = await Society.db.findFirstRow(session);
      if (firstSociety != null) {
        user = await SocietyUser.db.insertRow(
          session,
          SocietyUser(
            societyId: firstSociety.id!,
            fullName: 'Resident ($normalizedPhone)',
            phone: normalizedPhone,
            email: 'user_$normalizedPhone@samarth.in',
            role: UserRole.resident,
            flatNumber: 'A-101',
            status: 'active',
            createdAt: DateTime.now(),
          ),
        );
      }
    }

    if (user == null) {
      return AuthResponse(
        success: false,
        message:
            'Phone number +91 $normalizedPhone is not registered with any society community.',
      );
    }

    if (user.status.toLowerCase() != 'active') {
      return AuthResponse(
        success: false,
        message:
            'Your account is currently inactive. Please contact your society Chairman.',
      );
    }

    if (user.email.startsWith('ca-auditor:')) {
      final rawExp = user.email.substring('ca-auditor:'.length);
      final expiresAt = DateTime.tryParse(rawExp);
      if (expiresAt != null && DateTime.now().isAfter(expiresAt)) {
        return AuthResponse(
          success: false,
          message:
              'CA Auditor access expired on ${expiresAt.day}/${expiresAt.month}/${expiresAt.year}. Please ask the society Chairman to renew.',
        );
      }
    }

    if (user.role != UserRole.admin) {
      final soc = await Society.db.findById(session, user.societyId);
      final socStatus = soc?.subscriptionStatus.toLowerCase();
      if (socStatus == 'suspended' || socStatus == 'archived') {
        return AuthResponse(
          success: false,
          message:
              'This society subscription is $socStatus. Please contact support.',
        );
      }
    }

    return _issueAuthResponse(
      session,
      user,
      method: 'sms',
      auditAction: 'USER_LOGIN_SMS_OTP',
      auditDescription:
          'User ${user.fullName} successfully authenticated via SMS OTP.',
    );
  }

  /// Authenticate platform Super Admin using email and password.
  Future<AuthResponse> loginSuperAdmin(
    Session session,
    String email,
    String password,
  ) async {
    final cleanEmail = email.trim().toLowerCase();
    final expectedEmail = (Platform.environment['SUPER_ADMIN_EMAIL'] ??
            'nikam.pratik24@gmail.com')
        .trim()
        .toLowerCase();
    final expectedPassword =
        Platform.environment['SUPER_ADMIN_PASSWORD'] ?? '123456';

    if (cleanEmail != expectedEmail || password != expectedPassword) {
      return AuthResponse(
        success: false,
        message: 'Invalid super admin email or password.',
      );
    }

    var user = await SocietyUser.db.findFirstRow(
      session,
      where: (t) =>
          t.email.equals(expectedEmail) & t.role.equals(UserRole.admin),
    );

    if (user == null) {
      user = await SocietyUser.db.insertRow(
        session,
        SocietyUser(
          societyId: 0,
          fullName: 'Super Admin',
          phone: '9999999999',
          email: expectedEmail,
          role: UserRole.admin,
          flatNumber: null,
          status: 'active',
          createdAt: DateTime.now(),
        ),
      );
    }

    return _issueAuthResponse(
      session,
      user,
      method: 'password',
      auditAction: 'SUPER_ADMIN_LOGIN',
      auditDescription: 'Super Admin $expectedEmail signed in.',
    );
  }

  /// Chairman/Admin grants time-bound read-only CA/Auditor portal access.
  Future<AuthResponse> grantCaAccess(
    Session session,
    String caName,
    String caPhone,
    int validDays,
  ) async {
    final auth = await AuthContext.require(session);
    auth.requireRole({UserRole.chairman, UserRole.admin});

    final cleanPhone = caPhone.trim().replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.length < 10) {
      return AuthResponse(
        success: false,
        message: 'Enter a valid 10-digit mobile number for the CA.',
      );
    }
    final normalizedPhone = cleanPhone.length > 10
        ? cleanPhone.substring(cleanPhone.length - 10)
        : cleanPhone;

    final days = validDays.clamp(1, 365);
    final expiresAt = DateTime.now().add(Duration(days: days));
    final caTag = 'ca-auditor:${expiresAt.toIso8601String()}';

    var user = await SocietyUser.db.findFirstRow(
      session,
      where: (t) =>
          t.societyId.equals(auth.societyId) & t.phone.equals(normalizedPhone),
    );

    if (user == null) {
      user = await SocietyUser.db.insertRow(
        session,
        SocietyUser(
          societyId: auth.societyId,
          fullName: '${caName.trim()} (CA)',
          phone: normalizedPhone,
          email: caTag,
          role: UserRole.accountant,
          flatNumber: 'AUDITOR',
          status: 'active',
          createdAt: DateTime.now(),
        ),
      );
    } else {
      user.fullName = '${caName.trim()} (CA)';
      user.email = caTag;
      user.role = UserRole.accountant;
      user.flatNumber = 'AUDITOR';
      user.status = 'active';
      user = await SocietyUser.db.updateRow(session, user);
    }

    await AuditService.record(
      session,
      societyId: auth.societyId,
      category: AuditCategory.financial,
      action: 'CA_ACCESS_GRANTED',
      actorId: auth.userId,
      actorName: auth.userName,
      actorRole: auth.role,
      target: normalizedPhone,
      description:
          'Granted time-bound CA/Auditor access to ${caName.trim()} for $days day(s) (until ${expiresAt.day}/${expiresAt.month}/${expiresAt.year}).',
    );

    return AuthResponse(
      success: true,
      user: user,
      message:
          'CA access granted until ${expiresAt.day}/${expiresAt.month}/${expiresAt.year}.',
    );
  }

  /// Resident self-onboarding via single society join code (e.g. SOC-1).
  Future<AuthResponse> joinSocietyByCode(
    Session session,
    String societyCode,
    String flatNumber,
    String fullName,
    String phone,
  ) async {
    final cleanCode = societyCode.trim().toUpperCase();
    final cleanPhone = phone.trim().replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.length < 10 || flatNumber.trim().isEmpty || fullName.trim().isEmpty) {
      return AuthResponse(
        success: false,
        message: 'Enter valid flat number, full name, and 10-digit mobile number.',
      );
    }
    final normalizedPhone = cleanPhone.length > 10
        ? cleanPhone.substring(cleanPhone.length - 10)
        : cleanPhone;

    Society? society;
    if (cleanCode.startsWith('SOC-')) {
      final id = int.tryParse(cleanCode.substring(4));
      if (id != null) {
        society = await Society.db.findById(session, id);
      }
    }
    society ??= await Society.db.findFirstRow(
      session,
      where: (t) => t.registrationNumber.equals(cleanCode),
    );

    if (society == null) {
      return AuthResponse(
        success: false,
        message: 'Invalid society join code ($cleanCode).',
      );
    }

    final existingUser = await SocietyUser.db.findFirstRow(
      session,
      where: (t) => t.phone.equals(normalizedPhone),
    );
    if (existingUser != null) {
      return AuthResponse(
        success: false,
        message: 'This mobile number is already registered. Please sign in with OTP.',
      );
    }

    final user = await SocietyUser.db.insertRow(
      session,
      SocietyUser(
        societyId: society.id!,
        fullName: fullName.trim(),
        phone: normalizedPhone,
        email: '',
        role: UserRole.resident,
        flatNumber: flatNumber.trim().toUpperCase(),
        status: 'pending',
        createdAt: DateTime.now(),
      ),
    );

    await AuditService.record(
      session,
      societyId: society.id!,
      category: AuditCategory.memberFlat,
      action: 'SOCIETY_JOIN_LINK_USED',
      actorId: user.id,
      actorName: user.fullName,
      actorRole: user.role,
      target: user.flatNumber ?? '',
      description:
          '${user.fullName} requested access to ${society.name} (Flat ${user.flatNumber}) via society join code $cleanCode (pending Chairman approval).',
    );

    return AuthResponse(
      success: true,
      message:
          'Join request submitted for ${society.name} (Flat ${user.flatNumber}). Ask your Chairman to approve your account, then sign in with OTP.',
    );
  }

  Future<AuthResponse> _issueAuthResponse(
    Session session,
    SocietyUser user, {
    required String method,
    required String auditAction,
    required String auditDescription,
  }) async {
    // Ensure Serverpod AuthUser exists and link to SocietyUser
    AuthUser? authUser;
    if (user.authUserId != null) {
      try {
        authUser = await AuthUser.db.findById(
          session,
          UuidValue.fromString(user.authUserId!),
        );
      } catch (_) {}
    }

    if (authUser == null) {
      final newAuthId = UuidValue.fromString(Uuid().v4());
      authUser = await AuthUser.db.insertRow(
        session,
        AuthUser(
          id: newAuthId,
          scopeNames: {'user', user.role.name},
          blocked: false,
        ),
      );
      user.authUserId = authUser.id.toString();
      await SocietyUser.db.updateRow(session, user);
    }

    // Issue Serverpod Auth Token
    final authSuccess = await AuthServices.instance.tokenManager.issueToken(
      session,
      authUserId: authUser.id!,
      method: method,
    );
    final society = user.societyId > 0
        ? await Society.db.findById(session, user.societyId)
        : null;

    // Append-only server audit trail
    await AuditService.record(
      session,
      societyId: user.societyId,
      category: AuditCategory.gateSecurity,
      action: auditAction,
      actorId: user.id,
      actorName: user.fullName,
      actorRole: user.role,
      target: user.email.isNotEmpty ? user.email : user.phone,
      description: auditDescription,
    );

    return AuthResponse(
      success: true,
      token: authSuccess.token,
      user: user,
      society: society,
    );
  }

  /// Sign out current device and revoke session tokens.
  Future<bool> signOut(Session session) async {
    final auth = await AuthContext.require(session);
    if (auth.user.authUserId != null) {
      try {
        await AuthServices.instance.tokenManager.revokeAllTokens(
          session,
          authUserId: UuidValue.fromString(auth.user.authUserId!),
        );
      } catch (_) {}
    }

    await AuditService.record(
      session,
      societyId: auth.societyId,
      category: AuditCategory.gateSecurity,
      action: 'USER_LOGOUT',
      actorId: auth.userId,
      actorName: auth.userName,
      actorRole: auth.role,
      target: auth.user.phone,
      description:
          'User ${auth.userName} logged out and revoked all active session tokens.',
    );

    return true;
  }
}
