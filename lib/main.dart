import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const WifiAnalyzerApp());
}

class WifiAnalyzerApp extends StatelessWidget {
  const WifiAnalyzerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'فاحص أمان Wi-Fi',
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.teal,
      ),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const WifiMonitorScreen(),
    );
  }
}

class NetworkSnapshot {
  const NetworkSnapshot({
    required this.isOnline,
    required this.isWifi,
    required this.isMobile,
    required this.locationGranted,
    required this.ipv4List,
    required this.securityTips,
    required this.checkedAt,
  });

  final bool isOnline;
  final bool isWifi;
  final bool isMobile;
  final bool locationGranted;
  final List<String> ipv4List;
  final List<String> securityTips;
  final DateTime checkedAt;
}

class WifiMonitorScreen extends StatefulWidget {
  const WifiMonitorScreen({super.key});

  @override
  State<WifiMonitorScreen> createState() => _WifiMonitorScreenState();
}

class _WifiMonitorScreenState extends State<WifiMonitorScreen> {
  final Connectivity _connectivity = Connectivity();
  NetworkSnapshot? _snapshot;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _runDiagnostics();
  }

  Future<void> _runDiagnostics() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await _connectivity.checkConnectivity();
      final hasWifi = results.contains(ConnectivityResult.wifi);
      final hasMobile = results.contains(ConnectivityResult.mobile);
      final hasAnyConnection = results.any((r) => r != ConnectivityResult.none);

      final locStatus = await Permission.locationWhenInUse.status;
      final ipv4Addresses = <String>[];

      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback) {
            ipv4Addresses.add('${iface.name}: ${addr.address}');
          }
        }
      }

      const tips = <String>[
        'تأكد من استخدام تشفير WPA2 أو WPA3 وتجنب WEP أو الشبكات المفتوحة.',
        'غيّر كلمة مرور لوحة تحكم الراوتر الافتراضية واستخدم كلمة قوية.',
        'عطّل ميزة WPS في الراوتر لتقليل احتمالية هجمات التخمين.',
        'حدّث برمجيات الراوتر بانتظام لسد الثغرات الأمنية المعروفة.',
      ];

      if (!mounted) return;
      setState(() {
        _snapshot = NetworkSnapshot(
          isOnline: hasAnyConnection,
          isWifi: hasWifi,
          isMobile: hasMobile,
          locationGranted: locStatus.isGranted,
          ipv4List: ipv4Addresses,
          securityTips: tips,
          checkedAt: DateTime.now(),
        );
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'تعذر إتمام الفحص: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _requestLocationPermission() async {
    final status = await Permission.locationWhenInUse.request();
    if (status.isPermanentlyDenied) {
      await openAppSettings();
    }
    await _runDiagnostics();
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final snap = _snapshot;

    return Scaffold(
      appBar: AppBar(
        title: const Text('فاحص حالة وأمان الشبكة'),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _runDiagnostics,
            tooltip: 'إعادة الفحص',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: _runDiagnostics,
                            icon: const Icon(Icons.refresh),
                            label: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
                  )
                : snap == null
                    ? const SizedBox.shrink()
                    : RefreshIndicator(
                        onRefresh: _runDiagnostics,
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          snap.isWifi
                                              ? Icons.wifi
                                              : snap.isOnline
                                                  ? Icons.network_check
                                                  : Icons.wifi_off,
                                          size: 32,
                                          color: snap.isOnline
                                              ? Colors.teal
                                              : Colors.red,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                snap.isWifi
                                                    ? 'متصل بشبكة Wi-Fi'
                                                    : snap.isMobile
                                                        ? 'متصل ببيانات الهاتف'
                                                        : 'غير متصل بالإنترنت',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium,
                                              ),
                                              Text(
                                                'آخر تحديث: ${_formatTime(snap.checkedAt)}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    const Divider(),
                                    const SizedBox(height: 8),
                                    Text(
                                      'عناوين IP المحلية (IPv4):',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                    const SizedBox(height: 6),
                                    if (snap.ipv4List.isEmpty)
                                      const Text('لا يوجد عنوان IP محلي نشط.')
                                    else
                                      ...snap.ipv4List.map(
                                        (ip) => Padding(
                                          padding:
                                              const EdgeInsets.symmetric(
                                                  vertical: 2),
                                          child: Text(ip),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Card(
                              child: ListTile(
                                leading: Icon(
                                  snap.locationGranted
                                      ? Icons.location_on
                                      : Icons.location_off,
                                  color: snap.locationGranted
                                      ? Colors.teal
                                      : Colors.orange,
                                ),
                                title: const Text('إذن الموقع لتفاصيل الشبكة'),
                                subtitle: Text(
                                  snap.locationGranted
                                      ? 'ممنوح'
                                      : 'مطلوب على أندرويد لقراءة بيانات الشبكة اللاسلكية',
                                ),
                                trailing: snap.locationGranted
                                    ? const Icon(Icons.check_circle,
                                        color: Colors.teal)
                                    : FilledButton(
                                        onPressed: _requestLocationPermission,
                                        child: const Text('منح الإذن'),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'قائمة فحص حماية الشبكة',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const SizedBox(height: 8),
                                    ...snap.securityTips.map(
                                      (tip) => Padding(
                                        padding:
                                            const EdgeInsets.symmetric(
                                                vertical: 6),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Icon(
                                              Icons.shield_outlined,
                                              size: 20,
                                              color: Colors.teal,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(child: Text(tip)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
      ),
    );
  }
}
