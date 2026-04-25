import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _autoScan = true;
  bool _notifications = true;
  bool _darkMode = false;
  int _scanInterval = 30;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _autoScan = prefs.getBool('auto_scan') ?? true;
      _notifications = prefs.getBool('notifications') ?? true;
      _darkMode = prefs.getBool('dark_mode') ?? false;
      _scanInterval = prefs.getInt('scan_interval') ?? 30;
    });
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auto_scan', _autoScan);
    await prefs.setBool('notifications', _notifications);
    await prefs.setBool('dark_mode', _darkMode);
    await prefs.setInt('scan_interval', _scanInterval);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Configurações'),
      ),
      body: ListView(
        children: [
          _buildSectionHeader('Geral'),
          _buildSwitchTile(
            icon: Icons.dark_mode,
            title: 'Modo Escuro',
            subtitle: 'Ativar tema escuro',
            value: _darkMode,
            onChanged: (value) {
              setState(() => _darkMode = value);
              _saveSettings();
            },
          ),
          _buildSectionHeader('Monitoramento'),
          _buildSwitchTile(
            icon: Icons.autorenew,
            title: 'Escaneamento Automático',
            subtitle: 'Executar diagnósticos automaticamente',
            value: _autoScan,
            onChanged: (value) {
              setState(() => _autoScan = value);
              _saveSettings();
            },
          ),
          if (_autoScan)
            _buildIntervalSelector(),
          _buildSectionHeader('Notificações'),
          _buildSwitchTile(
            icon: Icons.notifications,
            title: 'Alertas de Problemas',
            subtitle: 'Notificar quando problemas forem detectados',
            value: _notifications,
            onChanged: (value) {
              setState(() => _notifications = value);
              _saveSettings();
            },
          ),
          _buildSectionHeader('Sobre'),
          _buildInfoTile(
            icon: Icons.info_outline,
            title: 'Versão',
            subtitle: '1.0.0',
          ),
          _buildInfoTile(
            icon: Icons.code,
            title: 'NetWatch',
            subtitle: 'Monitor de Rede Profissional',
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'NetWatch - Monitor de Rede Local\n\n'
              'Detecte conflitos de IP, loops de rede, '
              'problemas de latência e muito mais.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: Theme.of(context).colorScheme.primary),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.grey.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: Colors.grey.shade600),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
    );
  }

  Widget _buildIntervalSelector() {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(Icons.timer, color: Theme.of(context).colorScheme.primary),
      ),
      title: const Text('Intervalo de Escaneamento'),
      subtitle: Text('$_scanInterval segundos'),
      trailing: PopupMenuButton<int>(
        initialValue: _scanInterval,
        onSelected: (value) {
          setState(() => _scanInterval = value);
          _saveSettings();
        },
        itemBuilder: (context) => [
          const PopupMenuItem(value: 15, child: Text('15 segundos')),
          const PopupMenuItem(value: 30, child: Text('30 segundos')),
          const PopupMenuItem(value: 60, child: Text('1 minuto')),
          const PopupMenuItem(value: 300, child: Text('5 minutos')),
        ],
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$_scanInterval s'),
              const Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
      ),
    );
  }
}