import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:netwatch_app/services/netwatch_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const NetWatchApp());
}

class NetWatchApp extends StatelessWidget {
  const NetWatchApp({super.key});

  @override
  Widget build(BuildContext context) {
    final service = NetWatchService();
    service.init();
    
    return _ServiceProvider(
      service: service,
      child: MaterialApp(
        title: 'NetWatch',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0066FF)),
          appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0066FF), brightness: Brightness.dark),
          appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
        ),
        themeMode: ThemeMode.system,
        home: const MainNavigator(),
      ),
    );
  }
}

class _ServiceProvider extends InheritedWidget {
  final NetWatchService service;
  const _ServiceProvider({required this.service, required super.child});

  static NetWatchService of(BuildContext context) {
    final provider = context.dependOnInheritedWidgetOfExactType<_ServiceProvider>();
    return provider!.service;
  }

  @override
  bool updateShouldNotify(_ServiceProvider oldWidget) => false;
}

class MainNavigator extends StatefulWidget {
  const MainNavigator({super.key});

  @override
  State<MainNavigator> createState() => _MainNavigatorState();
}

class _MainNavigatorState extends State<MainNavigator> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final service = _ServiceProvider.of(context);
    
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          HomeScreen(service: service),
          DevicesScreen(service: service),
          HistoryScreen(service: service),
          const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.devices_outlined), selectedIcon: Icon(Icons.devices), label: 'Dispositivos'),
          NavigationDestination(icon: Icon(Icons.history_outlined), selectedIcon: Icon(Icons.history), label: 'Historico'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Ajustes'),
        ],
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final NetWatchService service;
  const HomeScreen({super.key, required this.service});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  WifiInfo? _networkInfo;
  List<NetworkIssue> _issues = [];
  bool _isLoading = true;
  bool _isMonitoring = false;

  @override
  void initState() {
    super.initState();
    _runDiagnostic();
  }

  Future<void> _runDiagnostic() async {
    setState(() => _isLoading = true);
    try {
      final result = await widget.service.runFullDiagnostic();
      setState(() {
        _networkInfo = result.networkInfo;
        _issues = result.issues;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('NetWatch'),
        actions: [
          IconButton(
            icon: Icon(_isMonitoring ? Icons.stop : Icons.play_arrow),
            onPressed: () {
              setState(() => _isMonitoring = !_isMonitoring);
              if (_isMonitoring) {
                widget.service.startMonitoring(const Duration(seconds: 30));
              } else {
                widget.service.stopMonitoring();
              }
            },
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _runDiagnostic),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _runDiagnostic,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                _buildStatusCard(),
                const SizedBox(height: 16),
                _buildNetworkInfoCard(),
                const SizedBox(height: 16),
                _buildActionsCard(),
                const SizedBox(height: 16),
                _buildIssuesCard(),
              ]),
            ),
    );
  }

  Widget _buildStatusCard() {
    final hasErrors = _issues.any((i) => i.severity == NetworkStatus.error);
    final hasWarnings = _issues.any((i) => i.severity == NetworkStatus.warning);
    final color = hasErrors ? Colors.red : hasWarnings ? Colors.orange : Colors.green;
    final text = hasErrors ? 'Problemas Criticos' : hasWarnings ? 'Alertas na Rede' : 'Rede Saudavel';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          Icon(hasErrors ? Icons.error : hasWarnings ? Icons.warning : Icons.check_circle, color: color, size: 40),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
            if (_isMonitoring) const Text('Monitoramento ativo', style: TextStyle(color: Colors.green)),
          ])),
        ]),
      ),
    );
  }

  Widget _buildNetworkInfoCard() {
    return Card(
      child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Informacoes da Rede', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const Divider(),
        _infoRow('Rede', _networkInfo?.ssid ?? 'Nao conectado'),
        _infoRow('IP Local', _networkInfo?.ipAddress ?? '-'),
        _infoRow('Gateway', _networkInfo?.gateway ?? '-'),
        _infoRow('Subnet', _networkInfo?.subnet ?? '-'),
      ])),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: TextStyle(color: Colors.grey.shade600)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
    ]));
  }

  Widget _buildActionsCard() {
    return Row(children: [
      Expanded(child: _actionBtn(Icons.radar, 'Escanear', _runDiagnostic)),
      const SizedBox(width: 12),
      Expanded(child: _actionBtn(Icons.speed, 'Latencia', () {})),
    ]);
  }

  Widget _actionBtn(IconData icon, String label, VoidCallback onTap) {
    return Card(child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12), child: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
      Icon(icon, size: 28, color: Theme.of(context).colorScheme.primary),
      const SizedBox(height: 8),
      Text(label),
    ]))));
  }

  Widget _buildIssuesCard() {
    if (_issues.isEmpty) {
      return Card(child: Padding(padding: const EdgeInsets.all(24), child: Column(children: [
        Icon(Icons.check_circle_outline, size: 48, color: Colors.green.shade600),
        const SizedBox(height: 8),
        const Text('Nenhum problema detectado', style: TextStyle(color: Colors.green)),
      ])));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Problemas Detectados (${_issues.length})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      ..._issues.map((issue) => Card(margin: const EdgeInsets.only(bottom: 8), child: ListTile(
        leading: Icon(issue.severity == NetworkStatus.error ? Icons.error : Icons.warning, 
          color: issue.severity == NetworkStatus.error ? Colors.red : Colors.orange),
        title: Text(issue.type.replaceAll('_', ' ')),
        subtitle: Text(issue.description),
      ))),
    ]);
  }
}

class DevicesScreen extends StatefulWidget {
  final NetWatchService service;
  const DevicesScreen({super.key, required this.service});

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  List<Device> _devices = [];
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _startScan();
  }

  Future<void> _startScan() async {
    setState(() => _isScanning = true);
    await widget.service.runFullDiagnostic();
    setState(() {
      _devices = widget.service.discoveredDevices;
      _isScanning = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dispositivos'), actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: _isScanning ? null : _startScan),
      ]),
      body: _isScanning && _devices.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _devices.isEmpty
              ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.device_hub, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  const Text('Nenhum dispositivo encontrado'),
                  const SizedBox(height: 16),
                  ElevatedButton(onPressed: _startScan, child: const Text('Escanear')),
                ]))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _devices.length,
                  itemBuilder: (context, index) {
                    final device = _devices[index];
                    return Card(margin: const EdgeInsets.only(bottom: 8), child: ListTile(
                      leading: const Icon(Icons.devices),
                      title: Text(device.ip),
                      subtitle: Text(device.hostname ?? device.type.name),
                      trailing: Text('${device.latency}ms'),
                    ));
                  },
                ),
    );
  }
}

class HistoryScreen extends StatelessWidget {
  final NetWatchService service;
  const HistoryScreen({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historico')),
      body: service.history.isEmpty
          ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.history, size: 64, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              const Text('Nenhum diagnostico realizado'),
            ]))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: service.history.length,
              itemBuilder: (context, index) {
                final result = service.history[index];
                final hasError = result.issues.any((i) => i.severity == NetworkStatus.error);
                return Card(margin: const EdgeInsets.only(bottom: 8), child: ListTile(
                  leading: Icon(hasError ? Icons.error : Icons.check_circle, color: hasError ? Colors.red : Colors.green),
                  title: Text('${result.issues.length} problema(s)'),
                  subtitle: Text(result.networkInfo.ssid ?? '-'),
                ));
              },
            ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Configuracoes')),
      body: ListView(children: [
        ListTile(leading: const Icon(Icons.info), title: const Text('Versao'), subtitle: const Text('1.0.0')),
        ListTile(leading: const Icon(Icons.code), title: const Text('NetWatch'), subtitle: const Text('Monitor de Rede')),
      ]),
    );
  }
}