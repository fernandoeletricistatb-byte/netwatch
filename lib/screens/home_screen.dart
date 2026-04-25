import 'package:flutter/material.dart';
import 'package:netwatch_app/services/netwatch_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class HomeScreen extends StatefulWidget {
  final NetWatchService? service;

  const HomeScreen({super.key, this.service});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late NetWatchService _service;
  late AnimationController _pulseController;
  
  NetworkInfo? _networkInfo;
  List<NetworkIssue> _issues = [];
  List<DiagnosticResult> _recentHistory = [];
  bool _isLoading = true;
  bool _isMonitoring = false;
  bool _isScanning = false;
  DateTime? _lastUpdate;
  String? _selectedSubnet;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? NetWatchService();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _initService();
  }

  Future<void> _initService() async {
    await _service.init();
    await _runDiagnostic();
  }

  Future<void> _runDiagnostic() async {
    setState(() => _isLoading = true);

    try {
      final result = await _service.runFullDiagnostic();
      
      setState(() {
        _networkInfo = result.networkInfo;
        _issues = result.issues;
        _recentHistory = _service.history.take(5).toList();
        _lastUpdate = DateTime.now();
        _isLoading = false;
      });

      if (result.issues.isNotEmpty && mounted) {
        await _showNotification(result.issues);
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _scanNetwork() async {
    if (_networkInfo?.ipAddress == null) return;
    
    setState(() => _isScanning = true);
    
    try {
      await _service.scanNetwork(_networkInfo!.ipAddress!);
    } catch (e) {
      // Ignore
    }
    
    setState(() => _isScanning = false);
  }

  Future<void> _showNotification(List<NetworkIssue> issues) async {
    final notifications = FlutterLocalNotificationsPlugin();
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await notifications.initialize(initSettings);

    final errors = issues.where((i) => i.severity == NetworkStatus.error).length;
    final warnings = issues.where((i) => i.severity == NetworkStatus.warning).length;

    String content = '';
    if (errors > 0) content += '$errors erro(s) ';
    if (warnings > 0) content += '$warnings alerta(s)';

    if (content.isNotEmpty) {
      await notifications.show(
        0,
        'Problemas na Rede',
        content,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'netwatch_alerts',
            'Alertas NetWatch',
            channelDescription: 'Notificações de problemas de rede',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );
    }
  }

  void _toggleMonitoring() {
    setState(() => _isMonitoring = !_isMonitoring);
    
    if (_isMonitoring) {
      _service.startMonitoring(const Duration(seconds: 30));
    } else {
      _service.stopMonitoring();
    }
  }

  Color _getSeverityColor(NetworkStatus status) {
    switch (status) {
      case NetworkStatus.error:
        return const Color(0xFFFF3B30);
      case NetworkStatus.warning:
        return const Color(0xFFFF9500);
      case NetworkStatus.ok:
        return const Color(0xFF34C759);
    }
  }

  IconData _getIssueIcon(String type) {
    switch (type) {
      case 'CONFLITO_IP':
        return Icons.warning_amber;
      case 'LATÊNCIA_ALTA':
        return Icons.speed;
      case 'LATÊNCIA_INSTÁVEL':
        return Icons.waves;
      case 'PERDA_DE_PACKETS':
        return Icons.cloud_off;
      case 'GATEWAY_INALCANCÁVEL':
        return Icons.router;
      case 'DNS_LENTO':
        return Icons.dns;
      case 'DNS_INDISPONÍVEL':
        return Icons.cloud_off;
      case 'ARP_DUPLICADO':
        return Icons.device_hub;
      default:
        return Icons.error_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 120,
            floating: false,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              title: const Text(
                'NetWatch',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 22,
                ),
              ),
              titlePadding: const EdgeInsets.only(left: 16, bottom: 16),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colorScheme.primary,
                      colorScheme.primary.withOpacity(0.8),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  return Container(
                    margin: const EdgeInsets.only(right: 8),
                    child: IconButton(
                      icon: Icon(
                        _isMonitoring ? Icons.sync : Icons.sync_disabled,
                        color: _isMonitoring 
                            ? Colors.white.withOpacity(0.5 + _pulseController.value * 0.5)
                            : Colors.white70,
                      ),
                      onPressed: _toggleMonitoring,
                      tooltip: _isMonitoring ? 'Parar monitoramento' : 'Iniciar monitoramento',
                    ),
                  );
                },
              ),
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white),
                onPressed: _isLoading ? null : _runDiagnostic,
                tooltip: 'Escanear',
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: _isLoading && _networkInfo == null
                ? const SizedBox(
                    height: 400,
                    child: Center(child: CircularProgressIndicator()),
                  )
                : Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStatusSection(),
                        const SizedBox(height: 20),
                        _buildNetworkInfoSection(),
                        const SizedBox(height: 20),
                        _buildQuickActionsSection(),
                        const SizedBox(height: 20),
                        _buildIssuesSection(),
                        const SizedBox(height: 20),
                        _buildRecentDiagnosticsSection(),
                        const SizedBox(height: 100),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusSection() {
    final hasErrors = _issues.any((i) => i.severity == NetworkStatus.error);
    final hasWarnings = _issues.any((i) => i.severity == NetworkStatus.warning);
    
    NetworkStatus status;
    String statusText;
    
    if (hasErrors) {
      status = NetworkStatus.error;
      statusText = 'Problemas Críticos';
    } else if (hasWarnings) {
      status = NetworkStatus.warning;
      statusText = 'Alertas na Rede';
    } else {
      status = NetworkStatus.ok;
      statusText = 'Rede Saudável';
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _getSeverityColor(status).withOpacity(0.15),
            _getSeverityColor(status).withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _getSeverityColor(status).withOpacity(0.3),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _getSeverityColor(status).withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hasErrors ? Icons.error_rounded : 
                  hasWarnings ? Icons.warning_rounded : Icons.check_circle_rounded,
                  color: _getSeverityColor(status),
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _getSeverityColor(status),
                      ),
                    ),
                    if (_lastUpdate != null)
                      Text(
                        'Atualizado: ${_formatTime(_lastUpdate!)}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              if (_isMonitoring)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.green.withOpacity(0.5),
                              blurRadius: 4,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'AO VIVO',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (_issues.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                _buildStatChip(
                  Icons.error,
                  _issues.where((i) => i.severity == NetworkStatus.error).length,
                  'Erros',
                  Colors.red,
                ),
                const SizedBox(width: 12),
                _buildStatChip(
                  Icons.warning,
                  _issues.where((i) => i.severity == NetworkStatus.warning).length,
                  'Alertas',
                  Colors.orange,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatChip(IconData icon, int count, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            '$count $label',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNetworkInfoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Informações da Rede',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: [
              _buildInfoRow(Icons.wifi, 'Rede', _networkInfo?.ssid ?? 'Não conectado', colorScheme.primary),
              const Divider(height: 24),
              _buildInfoRow(Icons.computer, 'IP Local', _networkInfo?.ipAddress ?? '-', Colors.blue),
              const Divider(height: 24),
              _buildInfoRow(Icons.router, 'Gateway', _networkInfo?.gateway ?? '-', Colors.purple),
              const Divider(height: 24),
              _buildInfoRow(Icons.grid_view, 'Subnet', _networkInfo?.subnet ?? '-', Colors.teal),
              const Divider(height: 24),
              _buildInfoRow(Icons.device_hub, 'BSSID', _networkInfo?.bssid ?? '-', Colors.orange),
              if (_networkInfo?.wifiIPv6 != null) ...[
                const Divider(height: 24),
                _buildInfoRow(Icons.language, 'IPv6', _networkInfo!.wifiIPv6!.substring(0, _networkInfo!.wifiIPv6!.length > 24 ? 24 : _networkInfo!.wifiIPv6!.length) + '...', Colors.indigo),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ações Rápidas',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                icon: Icons.radar,
                label: 'Escanear Rede',
                subtitle: 'Buscar dispositivos',
                color: colorScheme.primary,
                onTap: _isScanning ? null : _scanNetwork,
                isLoading: _isScanning,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildActionCard(
                icon: Icons.speed,
                label: 'Testar Latência',
                subtitle: 'Ping ao gateway',
                color: Colors.purple,
                onTap: _networkInfo?.gateway != null 
                    ? () => _testLatency(_networkInfo!.gateway!)
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                icon: Icons.dns,
                label: 'Testar DNS',
                subtitle: 'Verificar servidores',
                color: Colors.teal,
                onTap: _networkInfo?.gateway != null
                    ? () => _testDns()
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildActionCard(
                icon: Icons.device_hub,
                label: 'Verificar ARP',
                subtitle: 'Tabela ARP local',
                color: Colors.orange,
                onTap: _runDiagnostic,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String label,
    required String subtitle,
    required Color color,
    VoidCallback? onTap,
    bool isLoading = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: isLoading
                      ? SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: color,
                          ),
                        )
                      : Icon(icon, color: color, size: 24),
                ),
                const SizedBox(height: 12),
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIssuesSection() {
    if (_issues.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.green.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.green.withOpacity(0.3)),
        ),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.check_circle_outline, size: 48, color: Colors.green.shade600),
              const SizedBox(height: 12),
              Text(
                'Tudo certo!',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Nenhum problema detectado na rede',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Problemas Detectados (${_issues.length})',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        ..._issues.map((issue) => _buildIssueCard(issue)),
      ],
    );
  }

  Widget _buildIssueCard(NetworkIssue issue) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _getSeverityColor(issue.severity).withOpacity(0.3),
        ),
      ),
      child: ExpansionTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _getSeverityColor(issue.severity).withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            _getIssueIcon(issue.type),
            color: _getSeverityColor(issue.severity),
            size: 22,
          ),
        ),
        title: Text(
          issue.type.replaceAll('_', ' '),
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: _getSeverityColor(issue.severity),
          ),
        ),
        subtitle: Text(
          issue.description,
          style: TextStyle(
            fontSize: 13,
            color: Colors.grey.shade700,
          ),
        ),
        children: [
          if (issue.suggestion != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lightbulb_outline, color: Colors.blue, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        issue.suggestion!,
                        style: const TextStyle(
                          color: Colors.blue,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRecentDiagnosticsSection() {
    if (_recentHistory.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Diagnósticos Recentes',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        ..._recentHistory.take(3).map((result) => _buildHistoryCard(result)),
      ],
    );
  }

  Widget _buildHistoryCard(DiagnosticResult result) {
    final hasErrors = result.issues.any((i) => i.severity == NetworkStatus.error);
    final hasWarnings = result.issues.any((i) => i.severity == NetworkStatus.warning);
    
    Color statusColor;
    if (hasErrors) statusColor = Colors.red;
    else if (hasWarnings) statusColor = Colors.orange;
    else statusColor = Colors.green;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              hasErrors ? Icons.error : hasWarnings ? Icons.warning : Icons.check,
              color: statusColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${result.issues.length} problema(s)',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (result.avgLatency != null)
                  Text(
                    'Latência: ${result.avgLatency!.toStringAsFixed(0)}ms',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
              ],
            ),
          ),
          Text(
            _formatTime(result.timestamp),
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _testLatency(String host) async {
    final latency = await _service.getLatency(host);
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          latency > 0 
              ? 'Latência: ${latency}ms' 
              : 'Host inacessível',
        ),
        backgroundColor: latency > 0 && latency < 100 
            ? Colors.green 
            : Colors.orange,
      ),
    );
  }

  Future<void> _testDns() async {
    final issues = await _service.checkDns(_networkInfo?.gateway);
    if (!mounted) return;
    
    final dnsIssues = issues.where((i) => i.type.contains('DNS')).toList();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          dnsIssues.isEmpty 
              ? 'DNS OK' 
              : dnsIssues.first.description,
        ),
        backgroundColor: dnsIssues.isEmpty ? Colors.green : Colors.orange,
      ),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _service.stopMonitoring();
    super.dispose();
  }
}