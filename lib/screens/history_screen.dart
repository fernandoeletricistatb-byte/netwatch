import 'package:flutter/material.dart';
import 'package:netwatch_app/services/netwatch_service.dart';

class HistoryScreen extends StatefulWidget {
  final NetWatchService service;

  const HistoryScreen({super.key, required this.service});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  @override
  void initState() {
    super.initState();
    widget.service.init();
  }

  Color _getStatusColor(List<NetworkIssue> issues) {
    if (issues.any((i) => i.severity == NetworkStatus.error)) return Colors.red;
    if (issues.any((i) => i.severity == NetworkStatus.warning)) return Colors.orange;
    return Colors.green;
  }

  String _getStatusText(List<NetworkIssue> issues) {
    final errors = issues.where((i) => i.severity == NetworkStatus.error).length;
    final warnings = issues.where((i) => i.severity == NetworkStatus.warning).length;
    if (errors > 0) return '$errors erro(s)';
    if (warnings > 0) return '$warnings alerta(s)';
    return 'Rede OK';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Histórico'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            onPressed: () => _showClearDialog(),
          ),
        ],
      ),
      body: widget.service.history.isEmpty
          ? _buildEmptyState()
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: widget.service.history.length,
              itemBuilder: (context, index) {
                final result = widget.service.history[index];
                return _buildHistoryCard(result);
              },
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history, size: 80, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'Nenhum diagnóstico realizado',
            style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          Text(
            'Os diagnósticos aparecerão aqui',
            style: TextStyle(color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(DiagnosticResult result) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => _showDetailsSheet(result),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _getStatusColor(result.issues).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      result.issues.isEmpty
                          ? Icons.check_circle
                          : Icons.warning_rounded,
                      color: _getStatusColor(result.issues),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _formatDateTime(result.timestamp),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          result.networkInfo.ssid ?? 'Não conectado',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _getStatusColor(result.issues).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _getStatusText(result.issues),
                          style: TextStyle(
                            color: _getStatusColor(result.issues),
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (result.avgLatency != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          '${result.avgLatency!.toStringAsFixed(0)}ms',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              if (result.devices.isNotEmpty) ...[
                const Divider(height: 24),
                Row(
                  children: [
                    Icon(Icons.devices, size: 16, color: Colors.grey.shade600),
                    const SizedBox(width: 8),
                    Text(
                      '${result.devices.length} dispositivo(s) encontrado(s)',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showDetailsSheet(DiagnosticResult result) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => Container(
          padding: const EdgeInsets.all(24),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Detalhes do Diagnóstico',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              Text(
                _formatDateTime(result.timestamp),
                style: TextStyle(color: Colors.grey.shade600),
              ),
              const SizedBox(height: 24),
              _buildDetailSection(
                'Informações da Rede',
                Icons.wifi,
                [
                  _buildDetailItem('SSID', result.networkInfo.ssid ?? '-'),
                  _buildDetailItem('IP', result.networkInfo.ipAddress ?? '-'),
                  _buildDetailItem('Gateway', result.networkInfo.gateway ?? '-'),
                  _buildDetailItem('Subnet', result.networkInfo.subnet ?? '-'),
                ],
              ),
              const SizedBox(height: 16),
              _buildDetailSection(
                'Estatísticas',
                Icons.analytics,
                [
                  _buildDetailItem(
                    'Latência Média',
                    result.avgLatency != null
                        ? '${result.avgLatency!.toStringAsFixed(0)}ms'
                        : '-',
                  ),
                  _buildDetailItem(
                    'Dispositivos',
                    '${result.devices.length}',
                  ),
                ],
              ),
              if (result.issues.isNotEmpty) ...[
                const SizedBox(height: 16),
                _buildDetailSection(
                  'Problemas Detectados',
                  Icons.report_problem,
                  result.issues
                      .map((i) => _buildDetailItem(
                            i.type.replaceAll('_', ' '),
                            i.description,
                          ))
                      .toList(),
                ),
              ],
              if (result.devices.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Dispositivos (${result.devices.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 12),
                ...result.devices.take(10).map((device) => ListTile(
                      dense: true,
                      leading: const Icon(Icons.devices, size: 20),
                      title: Text(device.ip),
                      subtitle: Text(device.hostname ?? device.type.name),
                      trailing: Text('${device.latency}ms'),
                    )),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailSection(String title, IconData icon, List<Widget> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(children: items),
        ),
      ],
    );
  }

  Widget _buildDetailItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade700)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  void _showClearDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Limpar Histórico'),
        content: const Text('Tem certeza que deseja limpar todo o histórico?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () async {
              await _clearHistory();
              if (!mounted) return;
              Navigator.pop(context);
            },
            child: const Text('Limpar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _clearHistory() async {
    widget.service.history.clear();
    setState(() {});
  }

  String _formatDateTime(DateTime dt) {
    final now = DateTime.now();
    if (dt.day == now.day && dt.month == now.month && dt.year == now.year) {
      return 'Hoje ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    return '${dt.day}/${dt.month} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}