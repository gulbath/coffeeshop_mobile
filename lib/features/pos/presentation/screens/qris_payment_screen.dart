import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/constants/app_config.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/mock/mock_pos_store.dart';
import '../../../../core/utils/format_rupiah.dart';
import '../../../../core/widgets/bouncing_dots_loader.dart';
import '../../../../core/widgets/error_retry_view.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../data/repositories/pos_repository_impl.dart';
import '../../domain/entities/pos_entities.dart';

class QrisPaymentScreen extends ConsumerStatefulWidget {
  const QrisPaymentScreen({
    super.key,
    required this.transactionId,
    this.initialTransaction,
    this.pollingInterval = const Duration(seconds: 5),
  });

  final int transactionId;
  final PosTransaction? initialTransaction;
  final Duration pollingInterval;

  @override
  ConsumerState<QrisPaymentScreen> createState() => _QrisPaymentScreenState();
}

class _QrisPaymentScreenState extends ConsumerState<QrisPaymentScreen> {
  PosTransaction? _transaction;
  bool _isLoading = false;
  bool _isCheckingStatus = false;
  bool _isCancelling = false;
  String? _errorMessage;

  Timer? _countdownTimer;
  Timer? _pollingTimer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _transaction = widget.initialTransaction;
    if (_transaction == null) {
      _loadTransaction();
    } else {
      _syncCountdownAndPolling();
    }
  }

  @override
  void dispose() {
    _stopTimers();
    super.dispose();
  }

  void _stopTimers() {
    _countdownTimer?.cancel();
    _pollingTimer?.cancel();
  }

  Future<void> _loadTransaction() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final tx = await ref
          .read(posRepositoryProvider)
          .getTransactionDetail(widget.transactionId);
      if (!mounted) return;
      setState(() {
        _transaction = tx;
        _isLoading = false;
      });
      _syncCountdownAndPolling();
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Gagal memuat detail tagihan QRIS.';
        });
      }
    }
  }

  void _syncCountdownAndPolling() {
    _stopTimers();
    final tx = _transaction;
    if (tx == null || tx.status != TransactionStatus.pending) return;

    final expiresAt =
        tx.qrisExpiresAt ?? tx.createdAt.add(const Duration(minutes: 5));
    _updateRemaining(expiresAt);

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _updateRemaining(expiresAt);
      if (_remaining == Duration.zero) {
        // Tetap verifikasi ke server — klien tidak menandai status sepihak.
        _checkPaymentStatus(silent: true);
      }
    });

    _pollingTimer = Timer.periodic(widget.pollingInterval, (_) {
      if (mounted && _transaction?.status == TransactionStatus.pending) {
        _checkPaymentStatus(silent: true);
      }
    });
  }

  void _updateRemaining(DateTime expiresAt) {
    final diff = expiresAt.difference(DateTime.now());
    setState(() {
      _remaining = diff.isNegative ? Duration.zero : diff;
    });
  }

  Future<void> _checkPaymentStatus({bool silent = false}) async {
    if (_isCheckingStatus) return;
    setState(() {
      _isCheckingStatus = true;
      if (!silent) _errorMessage = null;
    });

    try {
      final snapshot = await ref
          .read(posRepositoryProvider)
          .checkPaymentStatus(widget.transactionId);
      if (!mounted) return;

      final nextTx = _transaction?.copyWith(status: snapshot.status);
      setState(() {
        _transaction = nextTx;
        _isCheckingStatus = false;
      });

      if (snapshot.status == TransactionStatus.paid) {
        _stopTimers();
        context.pushReplacement(
          AppRoutes.receiptPath(widget.transactionId),
          extra: {'fromPayment': true},
        );
      } else if (snapshot.status.isTerminal) {
        _stopTimers();
      } else if (!silent) {
        _showSnack('Pembayaran masih menunggu konfirmasi dari server.');
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isCheckingStatus = false;
        if (!silent) _errorMessage = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isCheckingStatus = false;
        if (!silent) {
          _errorMessage = 'Gagal memeriksa status pembayaran ke server.';
        }
      });
    }
  }

  Future<void> _confirmCancel() async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: const Text('Batalkan Transaksi QRIS'),
        content: const Text(
          'Tagihan QRIS ini akan dibatalkan dan stok bahan baku tidak dikurangi. Lanjutkan?',
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Tidak'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isCancelling = true);
    try {
      final cancelled = await ref
          .read(posRepositoryProvider)
          .cancelTransaction(widget.transactionId);
      if (!mounted) return;
      _stopTimers();
      setState(() {
        _transaction = cancelled;
        _isCancelling = false;
      });
      _showSnack('Transaksi QRIS telah dibatalkan.');
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _isCancelling = false);
      _showSnack(error.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isCancelling = false);
      _showSnack('Gagal membatalkan transaksi.', isError: true);
    }
  }

  String _formatCountdown(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: isError ? AppColors.error : AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final tx = _transaction;

    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran QRIS Dinamis')),
      body: SafeArea(
        child: _isLoading && tx == null
            ? const Padding(
                padding: EdgeInsets.all(AppSpacing.screenMargin),
                child: SkeletonListView(itemCount: 3),
              )
            : _errorMessage != null && tx == null
                ? ErrorRetryView(
                    message: _errorMessage!,
                    onRetry: _loadTransaction,
                  )
                : tx == null
                    ? const SizedBox.shrink()
                    : Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(
                              AppSpacing.screenMargin,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildStatusHeader(tx),
                                const SizedBox(height: AppSpacing.md),
                                if (tx.status == TransactionStatus.pending) ...[
                                  Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(
                                        AppSpacing.lg,
                                      ),
                                      child: Column(
                                        children: [
                                          Text(
                                            tx.invoiceNumber,
                                            key: const Key('qris_invoice_text'),
                                            style:
                                                AppTypography.labelLg().tabular,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            FormatRupiah.format(tx.totalAmount),
                                            key: const Key('qris_total_text'),
                                            style: AppTypography
                                                    .displayLgMobile(
                                              color: AppColors.primary,
                                            ).tabular,
                                          ),
                                          const SizedBox(height: AppSpacing.md),
                                          Container(
                                            padding: const EdgeInsets.all(
                                              AppSpacing.md,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.surface,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                AppRadius.card,
                                              ),
                                              border: Border.all(
                                                color: AppColors.border,
                                              ),
                                            ),
                                            child: QrImageView(
                                              key: const Key('qris_qr_view'),
                                              data: tx.qrisPayload ??
                                                  tx.invoiceNumber,
                                              version: QrVersions.auto,
                                              size: 210,
                                            ),
                                          ),
                                          const SizedBox(height: AppSpacing.md),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              const Icon(
                                                CupertinoIcons.timer,
                                                size: 16,
                                                color: AppColors.warning,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                'Berlaku ${_formatCountdown(_remaining)}',
                                                key: const Key(
                                                  'qris_countdown_text',
                                                ),
                                                style: AppTypography.labelLg(
                                                  color: AppColors.warning,
                                                ).tabular,
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Minta pelanggan memindai QR di atas. Status lunas hanya dikonfirmasi otomatis oleh server.',
                                            textAlign: TextAlign.center,
                                            style: AppTypography.labelSm(
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (_errorMessage != null) ...[
                                    const SizedBox(height: AppSpacing.sm),
                                    Text(
                                      _errorMessage!,
                                      textAlign: TextAlign.center,
                                      style: AppTypography.labelMd(
                                        color: AppColors.error,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: AppSpacing.md),
                                  ElevatedButton.icon(
                                    key: const Key('qris_check_status_button'),
                                    onPressed: _isCheckingStatus
                                        ? null
                                        : () => _checkPaymentStatus(),
                                    icon: _isCheckingStatus
                                        ? const BouncingDotsLoader.button()
                                        : const Icon(
                                            CupertinoIcons.refresh,
                                            size: 18,
                                          ),
                                    label: const Text('Cek Status Pembayaran'),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  OutlinedButton(
                                    key: const Key('qris_cancel_button'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.error,
                                    ),
                                    onPressed:
                                        _isCancelling ? null : _confirmCancel,
                                    child: _isCancelling
                                        ? const BouncingDotsLoader.button(
                                            color: AppColors.error,
                                          )
                                        : const Text('Batalkan Transaksi'),
                                  ),
                                  if (AppConfig.isMockApiEnabled) ...[
                                    const SizedBox(height: AppSpacing.md),
                                    _MockQrisSimulatorBox(
                                      onSimulatePaid: () {
                                        ref
                                            .read(mockPosStoreProvider)
                                            .simulateQrisStatus(
                                              tx.id,
                                              TransactionStatus.paid,
                                            );
                                        _checkPaymentStatus();
                                      },
                                      onSimulateExpired: () {
                                        ref
                                            .read(mockPosStoreProvider)
                                            .simulateQrisStatus(
                                              tx.id,
                                              TransactionStatus.expired,
                                            );
                                        _checkPaymentStatus();
                                      },
                                    ),
                                  ],
                                ] else ...[
                                  // Status terminal selain paid (expired / failed / cancelled)
                                  Card(
                                    child: Padding(
                                      padding: const EdgeInsets.all(
                                        AppSpacing.lg,
                                      ),
                                      child: Column(
                                        children: [
                                          const Icon(
                                            CupertinoIcons
                                                .xmark_circle_fill,
                                            size: 48,
                                            color: AppColors.error,
                                          ),
                                          const SizedBox(height: AppSpacing.sm),
                                          Text(
                                            'Transaksi ${tx.status.label}',
                                            key: const Key(
                                              'qris_terminal_status_title',
                                            ),
                                            style: AppTypography.headlineMd(),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            'Tagihan ${tx.invoiceNumber} berstatus ${tx.status.label.toLowerCase()}. Stok bahan baku tetap utuh.',
                                            textAlign: TextAlign.center,
                                            style: AppTypography.bodyMd(
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: AppSpacing.lg),
                                          ElevatedButton(
                                            onPressed: () => context.pop(),
                                            child:
                                                const Text('Kembali ke Kasir'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
      ),
    );
  }

  Widget _buildStatusHeader(PosTransaction tx) {
    final tone = switch (tx.status) {
      TransactionStatus.paid => StatusBadgeTone.success,
      TransactionStatus.pending => StatusBadgeTone.warning,
      _ => StatusBadgeTone.error,
    };

    return Row(
      children: [
        Expanded(
          child: Text('Status Pembayaran', style: AppTypography.labelMd()),
        ),
        StatusBadge(label: tx.status.label, tone: tone),
      ],
    );
  }
}

class _MockQrisSimulatorBox extends StatelessWidget {
  const _MockQrisSimulatorBox({
    required this.onSimulatePaid,
    required this.onSimulateExpired,
  });

  final VoidCallback onSimulatePaid;
  final VoidCallback onSimulateExpired;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      decoration: BoxDecoration(
        color: AppColors.infoSurface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.info.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Simulasi Webhook QRIS (Mode Mock Debug)',
            style: AppTypography.labelMd(color: AppColors.info),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              ActionChip(
                label: const Text('Simulasi Lunas'),
                onPressed: onSimulatePaid,
              ),
              ActionChip(
                label: const Text('Simulasi Kedaluwarsa'),
                onPressed: onSimulateExpired,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
