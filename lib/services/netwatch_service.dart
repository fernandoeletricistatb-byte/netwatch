import 'dart:async';
import 'dart:io';
import 'package:network_info_plus/network_info_plus.dart' as net;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dart_ping/dart_ping.dart';

enum NetworkStatus { ok, warning, error }

enum DeviceType { router, mobile, computer, printer, tv, unknown, iot }

class NetworkIssue {
  final String id;
  final String type;
  final String description;
  final NetworkStatus severity;
  final DateTime detectedAt;
  final String? suggestion;

  NetworkIssue({
    required this.id,
    required this.type,
    required this.description,
    required this.severity,
    required this.detectedAt,
    this.suggestion,
  });
}

class Device {
  final String ip;
  final String? macAddress;
  final String? hostname;
  final DeviceType type;
  final int latency;
  final bool isReachable;
  final DateTime lastSeen;

  Device({
    required this.ip,
    this.macAddress,
    this.hostname,
    required this.type,
    required this.latency,
    required this.isReachable,
    required this.lastSeen,
  });
}

class WifiInfo {
  final String? ssid;
  final String? bssid;
  final String? ipAddress;
  final String? gateway;
  final String? subnet;
  final String? broadcast;
  final String? wifiIPv6;
  final int? linkSpeed;
  final int? frequency;
  final String connectionType;

  WifiInfo({
    this.ssid, this.bssid, this.ipAddress, this.gateway, this.subnet,
    this.broadcast, this.wifiIPv6, this.linkSpeed, this.frequency,
    this.connectionType = 'wifi',
  });
}

class DiagnosticResult {
  final DateTime timestamp;
  final List<NetworkIssue> issues;
  final WifiInfo networkInfo;
  final List<Device> devices;
  final double? avgLatency;
  final String? dnsServer;

  DiagnosticResult({
    required this.timestamp,
    required this.issues,
    required this.networkInfo,
    required this.devices,
    this.avgLatency,
    this.dnsServer,
  });
}

class NetWatchService {
  final net.NetworkInfo _networkInfo = net.NetworkInfo();
  final Connectivity _connectivity = Connectivity();
  
  final List<NetworkIssue> _issues = [];
  final List<Device> _devices = [];
  final List<DiagnosticResult> _history = [];
  
  Timer? _monitorTimer;
  bool _isMonitoring = false;

  final _issuesController = StreamController<List<NetworkIssue>>.broadcast();
  final _devicesController = StreamController<List<Device>>.broadcast();
  final _wifiInfoController = StreamController<WifiInfo>.broadcast();

  Stream<List<NetworkIssue>> get issuesStream => _issuesController.stream;
  Stream<List<Device>> get devicesStream => _devicesController.stream;
  Stream<WifiInfo> get wifiInfoStream => _wifiInfoController.stream;

  bool get isMonitoring => _isMonitoring;
  List<Device> get discoveredDevices => _devices;
  List<DiagnosticResult> get history => _history;

  Future<void> init() async {}

  Future<WifiInfo> getNetworkInfo() async {
    try {
      final ssid = await _networkInfo.getWifiName();
      final bssid = await _networkInfo.getWifiBSSID();
      final ip = await _networkInfo.getWifiIP();
      final gateway = await _networkInfo.getWifiGatewayIP();
      final subnet = await _networkInfo.getWifiSubmask();
      final broadcast = await _networkInfo.getWifiBroadcast();
      final ipv6 = await _networkInfo.getWifiIPv6();
      final connectivity = await _connectivity.checkConnectivity();

      String connectionType = 'wifi';
      if (connectivity.contains(ConnectivityResult.mobile)) connectionType = 'mobile';
      else if (connectivity.contains(ConnectivityResult.ethernet)) connectionType = 'ethernet';

      return WifiInfo(
        ssid: ssid?.replaceAll('"', ''),
        bssid: bssid,
        ipAddress: ip,
        gateway: gateway,
        subnet: subnet,
        broadcast: broadcast,
        wifiIPv6: ipv6,
        connectionType: connectionType,
      );
    } catch (e) {
      return WifiInfo();
    }
  }

  Future<bool> pingHost(String host, {int count = 1, int timeout = 2}) async {
    try {
      final ping = Ping(host, count: count, timeout: timeout);
      final result = await ping.stream.first;
      return result.response != null;
    } catch (e) { return false; }
  }

  Future<int> getLatency(String host) async {
    try {
      final ping = Ping(host, count: 3, timeout: 3);
      final responses = <int>[];
      await for (final event in ping.stream) {
        if (event.response != null && event.response!.time != null) {
          responses.add(event.response!.time!.inMilliseconds);
        }
      }
      if (responses.isEmpty) return -1;
      return (responses.reduce((a, b) => a + b) / responses.length).round();
    } catch (e) { return -1; }
  }

  Future<List<NetworkIssue>> checkIpConflict(String ip) async {
    final issues = <NetworkIssue>[];
    if (ip.isEmpty) return issues;

    try {
      final interfaces = await NetworkInterface.list();
      final localIps = <String>[];
      
      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          if (addr.type == InternetAddressType.IPv4) localIps.add(addr.address);
        }
      }

      final uniqueIps = localIps.toSet();
      if (uniqueIps.length < localIps.length) {
        final counts = <String, int>{};
        for (final ip in localIps) counts[ip] = (counts[ip] ?? 0) + 1;
        
        for (final entry in counts.entries) {
          if (entry.value > 1) {
            issues.add(NetworkIssue(
              id: 'IP_CONFLICT_${DateTime.now().millisecondsSinceEpoch}',
              type: 'CONFLITO_IP',
              description: 'IP duplicado: ${entry.key}',
              severity: NetworkStatus.error,
              detectedAt: DateTime.now(),
              suggestion: 'Atribua IPs estaticos diferentes.',
            ));
          }
        }
      }
    } catch (e) {}

    return issues;
  }

  Future<List<NetworkIssue>> detectNetworkLoop(String gateway) async {
    final issues = <NetworkIssue>[];
    if (gateway.isEmpty) return issues;

    try {
      final ping = Ping(gateway, count: 10, timeout: 2);
      final responses = <int>[];
      int packetLoss = 0, totalPackets = 0;
      
      await for (final event in ping.stream) {
        totalPackets++;
        if (event.response != null && event.response!.time != null) {
          responses.add(event.response!.time!.inMilliseconds);
        } else { packetLoss++; }
      }

      if (responses.isEmpty) {
        issues.add(NetworkIssue(
          id: 'GATEWAY_DOWN_${DateTime.now().millisecondsSinceEpoch}',
          type: 'GATEWAY_INALCANCAVEL',
          description: 'Gateway nao responde',
          severity: NetworkStatus.error,
          detectedAt: DateTime.now(),
          suggestion: 'Verifique a conexao do roteador.',
        ));
        return issues;
      }

      final avgTime = responses.reduce((a, b) => a + b) / responses.length;
      final lossPercent = (packetLoss / totalPackets) * 100;

      if (avgTime > 500) {
        issues.add(NetworkIssue(
          id: 'HIGH_LATENCY_${DateTime.now().millisecondsSinceEpoch}',
          type: 'LATENCIA_ALTA',
          description: 'Latencia: ${avgTime.toStringAsFixed(0)}ms',
          severity: NetworkStatus.warning,
          detectedAt: DateTime.now(),
          suggestion: 'Possivel loop ou congestionamento.',
        ));
      }

      if (lossPercent > 20) {
        issues.add(NetworkIssue(
          id: 'PACKET_LOSS_${DateTime.now().millisecondsSinceEpoch}',
          type: 'PERDA_DE_PACKETS',
          description: 'Perda: ${lossPercent.toStringAsFixed(1)}%',
          severity: NetworkStatus.error,
          detectedAt: DateTime.now(),
          suggestion: 'Verifique cabos e possivel loop.',
        ));
      }

      if (responses.length >= 3) {
        final differences = <int>[];
        for (int i = 1; i < responses.length; i++) {
          differences.add((responses[i] - responses[i - 1]).abs());
        }
        final avgDiff = differences.reduce((a, b) => a + b) / differences.length;
        if (avgDiff > 300) {
          issues.add(NetworkIssue(
            id: 'VARIABLE_LATENCY_${DateTime.now().millisecondsSinceEpoch}',
            type: 'LATENCIA_INSTAVEL',
            description: 'Variacao: ${avgDiff.toStringAsFixed(0)}ms',
            severity: NetworkStatus.warning,
            detectedAt: DateTime.now(),
            suggestion: 'Possivel loop de broadcast.',
          ));
        }
      }
    } catch (e) {}

    return issues;
  }

  Future<List<NetworkIssue>> checkDns() async {
    final issues = <NetworkIssue>[];
    final dnsServers = ['8.8.8.8', '1.1.1.1'];
    
    for (final dns in dnsServers) {
      final latency = await getLatency(dns);
      if (latency > 0) {
        if (latency > 200) {
          issues.add(NetworkIssue(
            id: 'DNS_SLOW_${DateTime.now().millisecondsSinceEpoch}',
            type: 'DNS_LENTO',
            description: 'DNS $dns: ${latency}ms',
            severity: NetworkStatus.warning,
            detectedAt: DateTime.now(),
            suggestion: 'Considere usar outro DNS.',
          ));
        }
        return issues;
      }
    }

    issues.add(NetworkIssue(
      id: 'DNS_FAIL_${DateTime.now().millisecondsSinceEpoch}',
      type: 'DNS_INDISPONIVEL',
      description: 'Nenhum servidor DNS respondendo',
      severity: NetworkStatus.error,
      detectedAt: DateTime.now(),
      suggestion: 'Verifique a internet.',
    ));

    return issues;
  }

  DeviceType _guessDeviceType(String? hostname, String ip) {
    if (hostname == null) {
      if (ip.endsWith('.1') || ip.endsWith('.254')) return DeviceType.router;
      return DeviceType.unknown;
    }
    final h = hostname.toLowerCase();
    if (h.contains('router') || h.contains('gateway')) return DeviceType.router;
    if (h.contains('phone') || h.contains('android')) return DeviceType.mobile;
    if (h.contains('print') || h.contains('hp')) return DeviceType.printer;
    if (h.contains('tv') || h.contains('roku')) return DeviceType.tv;
    if (h.contains('alexa') || h.contains('nest')) return DeviceType.iot;
    if (h.contains('mac') || h.contains('desk')) return DeviceType.computer;
    return DeviceType.unknown;
  }

  Future<List<Device>> scanNetwork(String subnet) async {
    if (subnet.isEmpty) return [];

    final parts = subnet.split('.');
    if (parts.length != 4) return [];

    final baseSubnet = '${parts[0]}.${parts[1]}.${parts[2]}';
    final futures = <Future<Device?>>[];
    
    for (int i = 1; i <= 254; i++) {
      futures.add(_checkDevice('$baseSubnet.$i'));
    }

    final results = await Future.wait(futures);
    final devices = <Device>[];
    for (final device in results) {
      if (device != null) devices.add(device);
    }

    _devices.clear();
    _devices.addAll(devices);
    _devicesController.add(devices);
    
    return devices;
  }

  Future<Device?> _checkDevice(String ip) async {
    try {
      final pingable = await pingHost(ip, count: 1, timeout: 1);
      if (pingable) {
        final latency = await getLatency(ip);
        return Device(
          ip: ip, hostname: null, type: _guessDeviceType(null, ip),
          latency: latency >= 0 ? latency : 0, isReachable: true, lastSeen: DateTime.now(),
        );
      }
    } catch (_) {}
    return null;
  }

  Future<DiagnosticResult> runFullDiagnostic() async {
    final issues = <NetworkIssue>[];
    final info = await getNetworkInfo();
    final devices = <Device>[];
    
    double? avgLatency;
    String? dnsServer;

    if (info.ipAddress != null) {
      issues.addAll(await checkIpConflict(info.ipAddress!));
    }

    if (info.gateway != null) {
      issues.addAll(await detectNetworkLoop(info.gateway!));
      issues.addAll(await checkDns());
      avgLatency = (await getLatency(info.gateway!)).toDouble();
      dnsServer = info.gateway;
    } else {
      issues.addAll(await checkDns());
    }

    _issues.clear();
    _issues.addAll(issues);
    
    _issuesController.add(issues);
    _wifiInfoController.add(info);

    final result = DiagnosticResult(
      timestamp: DateTime.now(),
      issues: issues,
      networkInfo: info,
      devices: devices,
      avgLatency: avgLatency,
      dnsServer: dnsServer,
    );

    _history.insert(0, result);
    if (_history.length > 50) _history.removeLast();

    return result;
  }

  void startMonitoring(Duration interval) {
    if (_isMonitoring) return;
    _isMonitoring = true;
    _monitorTimer = Timer.periodic(interval, (_) => runFullDiagnostic());
  }

  void stopMonitoring() {
    _isMonitoring = false;
    _monitorTimer?.cancel();
    _monitorTimer = null;
  }

  void dispose() {
    stopMonitoring();
    _issuesController.close();
    _devicesController.close();
    _wifiInfoController.close();
  }
}