import 'package:serverpod/serverpod.dart';
import '../core/auth_context.dart';
import '../generated/protocol.dart';

class AccountingEndpoint extends Endpoint {
  /// Get vouchers for a society with optional status filter
  Future<List<VoucherRequest>> getVouchers(
    Session session,
    int societyId, {
    VoucherStatus? status,
  }) async {
    final auth = await AuthContext.require(session);
    auth.requireSociety(societyId);
    return await VoucherRequest.db.find(
      session,
      where: (t) =>
          t.societyId.equals(societyId) &
          (status != null ? t.status.equals(status) : Constant.bool(true)),
      orderBy: (t) => t.createdAt,
      orderDescending: true,
    );
  }

  /// Committee member creates a voucher expense request
  Future<VoucherRequest> createVoucherRequest(
    Session session,
    VoucherRequest request,
  ) async {
    final auth = await AuthContext.require(session);
    auth.requireRole({
      UserRole.chairman,
      UserRole.committee,
      UserRole.accountant,
      UserRole.admin,
    });
    request.societyId = auth.societyId;
    request.status = VoucherStatus.pendingApproval;
    return await VoucherRequest.db.insertRow(session, request);
  }

  /// Chairman approves voucher request
  Future<VoucherRequest?> approveVoucher(
    Session session,
    int voucherId,
    String approvedByName,
  ) async {
    final auth = await AuthContext.require(session);
    auth.requireRole({UserRole.chairman, UserRole.admin});
    final voucher = await VoucherRequest.db.findById(session, voucherId);
    if (voucher == null) return null;
    auth.requireSociety(voucher.societyId);

    voucher.status = VoucherStatus.approved;
    voucher.approvedByName = auth.userName;
    voucher.approvedAt = DateTime.now();

    return await VoucherRequest.db.updateRow(session, voucher);
  }

  /// Chairman rejects voucher request
  Future<VoucherRequest?> rejectVoucher(
    Session session,
    int voucherId,
    String reason,
  ) async {
    final auth = await AuthContext.require(session);
    auth.requireRole({UserRole.chairman, UserRole.admin});
    final voucher = await VoucherRequest.db.findById(session, voucherId);
    if (voucher == null) return null;
    auth.requireSociety(voucher.societyId);

    voucher.status = VoucherStatus.rejected;
    voucher.rejectionReason = reason;

    return await VoucherRequest.db.updateRow(session, voucher);
  }

  /// Accountant-only action: Post approved voucher into the double-entry financial ledger
  Future<LedgerEntry> postVoucherToLedger(
    Session session,
    int voucherId,
    String postedByName,
    String description,
    double debit,
    double credit,
  ) async {
    final auth = await AuthContext.require(session);
    auth.requireRole({UserRole.accountant, UserRole.admin});
    final voucher = await VoucherRequest.db.findById(session, voucherId);
    if (voucher != null) {
      auth.requireSociety(voucher.societyId);
      voucher.status = VoucherStatus.postedToLedger;
      await VoucherRequest.db.updateRow(session, voucher);
    }

    final entry = LedgerEntry(
      societyId: voucher?.societyId ?? auth.societyId,
      entryNumber:
          'JE-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      voucherId: voucherId,
      entryDate: DateTime.now(),
      description: description,
      postedByName: auth.userName,
      totalDebit: debit,
      totalCredit: credit,
      postedAt: DateTime.now(),
    );

    return await LedgerEntry.db.insertRow(session, entry);
  }

  /// Fetch financial ledger entries
  Future<List<LedgerEntry>> getLedgerEntries(
    Session session,
    int societyId,
  ) async {
    final auth = await AuthContext.require(session);
    auth.requireSociety(societyId);
    return await LedgerEntry.db.find(
      session,
      where: (t) => t.societyId.equals(societyId),
      orderBy: (t) => t.entryDate,
      orderDescending: true,
    );
  }

  /// Fetch chart of accounts
  Future<List<LedgerAccount>> getLedgerAccounts(
    Session session,
    int societyId,
  ) async {
    final auth = await AuthContext.require(session);
    auth.requireSociety(societyId);
    return await LedgerAccount.db.find(
      session,
      where: (t) => t.societyId.equals(societyId),
      orderBy: (t) => t.accountCode,
    );
  }
}
