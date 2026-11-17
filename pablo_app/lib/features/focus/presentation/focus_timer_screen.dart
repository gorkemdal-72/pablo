import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/network/api_client.dart';

// Odak sayacı: süreyi sunucu kendi saatiyle ölçer, uygulamadan çıkmak serbesttir.
// shortcut: süre dolduğunda uygulama kapalıysa bildirim yok, açılınca otomatik kaydedilir; local notifications eklenince bildirim at
class FocusTimerScreen extends StatefulWidget {
  const FocusTimerScreen({super.key});

  @override
  State<FocusTimerScreen> createState() => _FocusTimerScreenState();
}

class _FocusTimerScreenState extends State<FocusTimerScreen> {
  static const _durations = [25, 50, 90];

  Map<String, dynamic>? _session;
  int _planned = 25;
  bool _isLoading = true;
  bool _isBusy = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _loadActive();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Duration get _remaining {
    final session = _session!;
    final startedAt = DateTime.parse(session['startedAt']).toLocal();
    final end = startedAt.add(Duration(minutes: session['plannedMinutes']));
    final left = end.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  int get _elapsedMinutes {
    final startedAt = DateTime.parse(_session!['startedAt']).toLocal();
    return DateTime.now().difference(startedAt).inMinutes.clamp(0, _session!['plannedMinutes'] as int);
  }

  void _tick() {
    if (_session == null || !mounted) return;
    if (_remaining == Duration.zero && !_isBusy) {
      _finish();
    } else {
      setState(() {});
    }
  }

  void _showMessage(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // Uygulama kapanıp açıldıysa sunucudaki yarım seansı geri yükle
  Future<void> _loadActive() async {
    try {
      final res = await ApiClient.dio.get('/tracking/focus/active');
      if (mounted) setState(() => _session = res.data is Map ? Map<String, dynamic>.from(res.data) : null);
    } catch (e) {
      _showMessage(ApiClient.errorMessage(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _start() async {
    setState(() => _isBusy = true);
    try {
      final res = await ApiClient.dio.post('/tracking/focus/start', data: {'plannedMinutes': _planned});
      if (mounted) setState(() => _session = Map<String, dynamic>.from(res.data));
    } catch (e) {
      _showMessage(ApiClient.errorMessage(e));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _finish() async {
    setState(() => _isBusy = true);
    try {
      final res = await ApiClient.dio.post('/tracking/focus/${_session!['id']}/finish');
      final minutes = res.data['minutes'] as int;
      _showMessage(minutes > 0 ? '+$minutes dk odak kaydedildi!' : '1 dakikadan kısa seans kaydedilmedi.');
      if (mounted) setState(() => _session = null);
    } catch (e) {
      _showMessage(ApiClient.errorMessage(e));
      // Seans sunucuda zaten kapanmış olabilir; ekranı sunucuyla eşitle
      await _loadActive();
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _confirmEarlyFinish() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Seansı bitir?'),
        content: Text('Şimdi bitirirsen $_elapsedMinutes dakika kaydedilir.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Devam et')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Bitir')),
        ],
      ),
    );
    if (confirmed == true) await _finish();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Odak Sayacı')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _isLoading
              ? const CircularProgressIndicator()
              : (_session == null ? _buildSetup() : _buildRunning()),
        ),
      ),
    );
  }

  Widget _buildSetup() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.psychology, size: 64, color: Colors.orange),
        const SizedBox(height: 16),
        const Text('Ne kadar odaklanacaksın?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: _durations.map((d) {
            return ChoiceChip(
              label: Text('$d dk'),
              selected: _planned == d,
              onSelected: (_) => setState(() => _planned = d),
            );
          }).toList(),
        ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          icon: const Icon(Icons.play_arrow),
          label: const Text('Başlat'),
          onPressed: _isBusy ? null : _start,
        ),
        const SizedBox(height: 16),
        const Text(
          'Uygulamadan çıksan da sayaç devam eder. Süreyi sunucu ölçer, bitince Beyin statına eklenir.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildRunning() {
    final remaining = _remaining;
    final planned = Duration(minutes: _session!['plannedMinutes']);
    final progress = 1 - remaining.inSeconds / planned.inSeconds;
    final mm = remaining.inMinutes.toString().padLeft(2, '0');
    final ss = (remaining.inSeconds % 60).toString().padLeft(2, '0');

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 220,
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  strokeWidth: 10,
                  backgroundColor: Colors.grey.withOpacity(0.2),
                  color: Colors.orange,
                ),
              ),
              Text(
                '$mm:$ss',
                semanticsLabel: '$mm dakika $ss saniye kaldı',
                style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        OutlinedButton.icon(
          icon: const Icon(Icons.stop),
          label: const Text('Şimdi Bitir'),
          onPressed: _isBusy ? null : _confirmEarlyFinish,
        ),
      ],
    );
  }
}
