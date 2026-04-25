import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:netwatch_app/services/netwatch_service.dart';

class DevicesScreen extends StatefulWidget {
  final NetWatchService service;

  const DevicesScreen({super.key, required this.service});

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  List<Device> _devices = [];
  bool _isScanning = false;
  String _searchQuery = '';
  DeviceType? _filterType;

  @override
  void initState() {
    super.initState();
    widget.service.devicesStream.listen((devices) {
      setState(() => _devices = devices);
    });
    _startScan();
  }

  Future<void> _startScan() async {
    setState(() => _isScanning = true);
    await widget.service.runFullDiagnostic();
    setState(() => _isScanning = false);
  }

  IconData _getDeviceIcon(DeviceType type) {
    switch (type) {
      case DeviceType.router:
        return Icons.router;
      case DeviceType.mobile:
        return Icons.phone_android;
      case DeviceType.computer:
        return Icons.computer;
      case DeviceType.printer:
        return Icons.print;
      case DeviceType.tv:
        return Icons.tv;
      case DeviceType.iot:
        return Icons.devices;
      case DeviceType.unknown:
        return Icons.device_hub;
    }
  }

  Color _getDeviceColor(DeviceType type) {
    switch (type) {
      case DeviceType.router:
        return Colors.purple;
      case DeviceType.mobile:
        return Colors.blue;
      case DeviceType.computer:
        return Colors.teal;
      case DeviceType.printer:
        return Colors.orange;
      case DeviceType.tv:
        return Colors.red;
      case DeviceType.iot:
        return Colors.green;
      case DeviceType.unknown:
        return Colors.grey;
    }
  }

  List<Device> get _filteredDevices {
    return _devices.where((device) {
      final matchesSearch = _searchQuery.isEmpty ||
          device.ip.contains(_searchQuery) ||
          (device.hostname?.toLowerCase().contains(_searchQuery.toLowerCase()) ?? false);
      final matchesType = _filterType == null || device.type == _filterType;
      return matchesSearch && matchesType;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dispositivos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _isScanning ? null : _startScan,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Buscar por IP ou nome...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
              ),
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _buildFilterChip(null, 'Todos'),
                _buildFilterChip(DeviceType.router, 'Roteadores'),
                _buildFilterChip(DeviceType.computer, 'Computadores'),
                _buildFilterChip(DeviceType.mobile, 'Mobile'),
                _buildFilterChip(DeviceType.iot, 'IoT'),
                _buildFilterChip(DeviceType.printer, 'Impressoras'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _isScanning && _devices.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _filteredDevices.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _filteredDevices.length,
                        itemBuilder: (context, index) {
                          final device = _filteredDevices[index];
                          return _buildDeviceCard(device);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(DeviceType? type, String label) {
    final isSelected = _filterType == type;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => setState(() => _filterType = type),
        selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.2),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.device_hub, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'Nenhum dispositivo encontrado',
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _startScan,
            icon: const Icon(Icons.radar),
            label: const Text('Escanear Rede'),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceCard(Device device) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _getDeviceColor(device.type).withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            _getDeviceIcon(device.type),
            color: _getDeviceColor(device.type),
          ),
        ),
        title: Text(
          device.hostname ?? device.ip,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('IP: ${device.ip}'),
            if (device.macAddress != null) Text('MAC: ${device.macAddress}'),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: device.latency > 0 && device.latency < 100
                    ? Colors.green.withOpacity(0.1)
                    : Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                device.latency > 0 ? '${device.latency}ms' : 'N/A',
                style: TextStyle(
                  color: device.latency > 0 && device.latency < 100
                      ? Colors.green
                      : Colors.orange,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              device.type.name.toUpperCase(),
              style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
            ),
          ],
        ),
        onTap: () => _showDeviceDetails(device),
      ),
    );
  }

  void _showDeviceDetails(Device device) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _getDeviceColor(device.type).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _getDeviceIcon(device.type),
                    color: _getDeviceColor(device.type),
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.hostname ?? 'Dispositivo Desconhecido',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        device.type.name.toUpperCase(),
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildDetailRow(Icons.computer, 'Endereço IP', device.ip),
            if (device.macAddress != null)
              _buildDetailRow(Icons.memory, 'Endereço MAC', device.macAddress!),
            _buildDetailRow(Icons.speed, 'Latência', '${device.latency}ms'),
            _buildDetailRow(Icons.schedule, 'Última vez visto',
                '${device.lastSeen.hour}:${device.lastSeen.minute.toString().padLeft(2, '0')}'),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: device.ip));
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('IP copiado!')),
                      );
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('Copiar IP'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final result = await widget.service.pingHost(device.ip);
                      if (!mounted) return;
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            result ? 'Host respondendo!' : 'Host não responde',
                          ),
                          backgroundColor: result ? Colors.green : Colors.red,
                        ),
                      );
                    },
                    icon: const Icon(Icons.network_ping),
                    label: const Text('Testar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade600),
          const SizedBox(width: 12),
          Text(label, style: TextStyle(color: Colors.grey.shade600)),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}