import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Revela o [child] com transição suave de opacidade, deslocamento e escala
/// assim que o elemento entra na área visível durante a rolagem da página
/// ou quando acionado por [gatilhoReanimar] (ex.: clique na navbar).
class AnimacaoEntradaScroll extends StatefulWidget {
  final ScrollController scrollController;
  final Widget child;
  final Duration duracao;
  final Duration atraso;
  final Offset deslocamento;
  final double escalaInicial;
  final double limiarVisibilidade;
  final bool reanimarAoSair;
  final ValueListenable<int>? gatilhoReanimar;

  const AnimacaoEntradaScroll({
    super.key,
    required this.scrollController,
    required this.child,
    this.duracao = const Duration(milliseconds: 650),
    this.atraso = Duration.zero,
    this.deslocamento = const Offset(0, 0.08),
    this.escalaInicial = 0.98,
    this.limiarVisibilidade = 0.96,
    this.reanimarAoSair = true,
    this.gatilhoReanimar,
  });

  @override
  State<AnimacaoEntradaScroll> createState() => _AnimacaoEntradaScrollState();
}

class _AnimacaoEntradaScrollState extends State<AnimacaoEntradaScroll>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacidade;
  late final Animation<Offset> _posicao;
  late final Animation<double> _escala;

  bool _revelado = false;
  Timer? _timerAtraso;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duracao,
    );

    final curva = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    _opacidade = Tween<double>(begin: 0.0, end: 1.0).animate(curva);
    _posicao = Tween<Offset>(
      begin: widget.deslocamento,
      end: Offset.zero,
    ).animate(curva);
    _escala = Tween<double>(
      begin: widget.escalaInicial,
      end: 1.0,
    ).animate(curva);

    widget.scrollController.addListener(_verificarVisibilidade);
    widget.gatilhoReanimar?.addListener(_reproduzirAgora);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _verificarVisibilidade();
    });
  }

  @override
  void didUpdateWidget(covariant AnimacaoEntradaScroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_verificarVisibilidade);
      widget.scrollController.addListener(_verificarVisibilidade);
    }
    if (oldWidget.gatilhoReanimar != widget.gatilhoReanimar) {
      oldWidget.gatilhoReanimar?.removeListener(_reproduzirAgora);
      widget.gatilhoReanimar?.addListener(_reproduzirAgora);
    }
  }

  @override
  void dispose() {
    _timerAtraso?.cancel();
    widget.scrollController.removeListener(_verificarVisibilidade);
    widget.gatilhoReanimar?.removeListener(_reproduzirAgora);
    _controller.dispose();
    super.dispose();
  }

  void _reproduzirAgora() {
    if (!mounted) return;
    _timerAtraso?.cancel();
    _revelado = true;
    _controller.reset();

    final espera = widget.atraso + const Duration(milliseconds: 140);
    _timerAtraso = Timer(espera, () {
      if (mounted) {
        _controller.forward();
      }
    });
  }

  void _verificarVisibilidade() {
    if (!mounted) return;

    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;

    final topo = renderObject.localToGlobal(Offset.zero).dy;
    final fundo = topo + renderObject.size.height;
    final alturaViewport = MediaQuery.sizeOf(context).height;

    final estaVisivel =
        topo <= alturaViewport * widget.limiarVisibilidade && fundo >= 40;

    if (estaVisivel && !_revelado) {
      _revelado = true;
      _timerAtraso?.cancel();

      if (widget.atraso == Duration.zero) {
        _controller.forward();
      } else {
        _timerAtraso = Timer(widget.atraso, () {
          if (mounted) {
            _controller.forward();
          }
        });
      }
    } else if (widget.reanimarAoSair && _revelado) {
      final completamenteFora = topo > alturaViewport + 24 || fundo < -24;
      if (completamenteFora) {
        _timerAtraso?.cancel();
        _revelado = false;
        _controller.reset();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacidade,
      child: SlideTransition(
        position: _posicao,
        child: ScaleTransition(
          scale: _escala,
          child: widget.child,
        ),
      ),
    );
  }
}
