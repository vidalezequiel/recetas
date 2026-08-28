import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/recipe.dart';

class CookingModeScreen extends StatefulWidget {
  const CookingModeScreen({super.key, required this.recipe});

  final Recipe recipe;

  @override
  State<CookingModeScreen> createState() => _CookingModeScreenState();
}

class _CookingModeScreenState extends State<CookingModeScreen> {
  final _pageController = PageController();
  int _currentStep = 0;
  int _seconds = 0;
  Timer? _timer;

  bool get _isLastStep => _currentStep == widget.recipe.steps.length - 1;

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _toggleTimer() {
    if (_timer?.isActive ?? false) {
      _timer?.cancel();
      setState(() {});
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
    setState(() {});
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() => _seconds = 0);
  }

  void _next() {
    if (_isLastStep) {
      _finishRecipe();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _finishRecipe() {
    _timer?.cancel();
    showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 34,
                backgroundColor: Color(0xFFDFFF64),
                child: Icon(
                  Icons.check_rounded,
                  size: 38,
                  color: Color(0xFF171713),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                '¡Listo para comer!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.7,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Terminaste ${widget.recipe.title}. Esto tiene una pinta tremenda.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF67665E), height: 1.4),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  Navigator.of(this.context).popUntil((route) => route.isFirst);
                },
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  backgroundColor: const Color(0xFF171713),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: const Text(
                  'Volver al inicio',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _timerText {
    final minutes = (_seconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.recipe.steps;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF171713),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          leading: IconButton(
            onPressed: _confirmExit,
            icon: const Icon(Icons.close_rounded),
          ),
          title: Text(
            'Paso ${_currentStep + 1} de ${steps.length}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          centerTitle: true,
          actions: [
            IconButton(
              tooltip: 'La pantalla permanecerá activa',
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Modo cocina activo: mantenemos esta vista lista para usar.',
                  ),
                  behavior: SnackBarBehavior.floating,
                ),
              ),
              icon: const Icon(Icons.lightbulb_outline_rounded),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(5),
            child: LinearProgressIndicator(
              value: (_currentStep + 1) / steps.length,
              minHeight: 5,
              backgroundColor: Colors.white12,
              valueColor: const AlwaysStoppedAnimation(Color(0xFFDFFF64)),
            ),
          ),
        ),
        body: PageView.builder(
          controller: _pageController,
          itemCount: steps.length,
          onPageChanged: (index) {
            _timer?.cancel();
            setState(() {
              _currentStep = index;
              _seconds = 0;
            });
          },
          itemBuilder: (context, index) => Padding(
            padding: const EdgeInsets.fromLTRB(24, 44, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${index + 1}'.padLeft(2, '0'),
                  style: const TextStyle(
                    color: Color(0xFFDFFF64),
                    fontSize: 15,
                    letterSpacing: 1.8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  steps[index],
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    height: 1.18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -1,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.timer_outlined, color: Colors.white70),
                      const SizedBox(width: 12),
                      Text(
                        _timerText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const Spacer(),
                      if (_seconds > 0)
                        IconButton(
                          onPressed: _resetTimer,
                          color: Colors.white70,
                          icon: const Icon(Icons.replay_rounded),
                        ),
                      FilledButton.icon(
                        onPressed: _toggleTimer,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFDFFF64),
                          foregroundColor: const Color(0xFF171713),
                        ),
                        icon: Icon(
                          _timer?.isActive ?? false
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                        label: Text(
                          _timer?.isActive ?? false ? 'Pausar' : 'Iniciar',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          child: Row(
            children: [
              if (_currentStep > 0)
                IconButton.outlined(
                  onPressed: () => _pageController.previousPage(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOut,
                  ),
                  color: Colors.white,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              if (_currentStep > 0) const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _next,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(58),
                    backgroundColor: const Color(0xFFDFFF64),
                    foregroundColor: const Color(0xFF171713),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(19),
                    ),
                  ),
                  icon: Icon(
                    _isLastStep
                        ? Icons.check_rounded
                        : Icons.arrow_forward_rounded,
                  ),
                  label: Text(
                    _isLastStep ? 'Terminar receta' : 'Siguiente paso',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmExit() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Salir del modo cocinar?'),
        content: const Text('Vas a perder el paso actual y el temporizador.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Seguir cocinando'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }
}
