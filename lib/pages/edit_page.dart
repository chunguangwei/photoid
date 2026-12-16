import '../theme/app_theme.dart';
import '../widgets/kb_range_dialog.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_helpers.dart';
import '../models/photo_spec.dart';
import '../services/image_pipeline.dart';
import 'crop_editor.dart';
import 'result_page.dart';
import 'scan_effect.dart';

/// 处理页：执行流水线（抠图→换底→裁剪→压缩），展示效果预览。
class EditPage extends StatefulWidget {
  const EditPage(
      {super.key,
      required this.sourcePath,
      required this.spec,
      this.flipHorizontal = false,
      this.initialName,
      this.onDelivered,
      this.fixedRequirements = false});

  final Future<void> Function(Uint8List, PhotoSpec, String)? onDelivered;
  final String? initialName;
  final bool fixedRequirements;

  final String sourcePath;
  final PhotoSpec spec;

  /// 前置摄像头拍摄时为 true（补偿预览镜像）
  final bool flipHorizontal;

  @override
  State<EditPage> createState() => _EditPageState();
}

class _EditPageState extends State<EditPage> {
  late PhotoSpec _spec;
  PipelineStep _step = PipelineStep.preparing;
  PipelineResult? _result;
  String? _error;
  bool _showOriginal = false;
  bool _regenerating = false;
  int _backgroundSeq = 0;
  bool _switchingBackground = false;

  /// 面部精修强度 0–1（磨皮/匀肤/提亮/轻度瘦脸）。
  ///
  /// **每次进入处理页都从 0 开始，刻意不做持久化。** 用户看到的第一版成片
  /// 必须是「原样处理」的结果——效果是否要加、加多少，应该由用户对着自己
  /// 这张照片当场决定。沿用上次的强度意味着换了一张照片还在套旧参数，
  /// 用户甚至不知道自己看到的是被修过的。
  double _beauty = 0;

  /// 画质清晰度强度 0–1（锐化/局部对比/通透度）。同样默认 0、不持久化。
  double _clarity = 0;

  /// 预览用合成图缓存（效果重算产物）
  Uint8List? _previewJpg;

  /// 效果重算：只认最新一次请求（序号比对），避免快速拖动时旧结果覆盖新结果
  int _effectsSeq = 0;
  bool _effectsBusy = false;
  Timer? _effectsDebounce;

  /// 导出中（生成成片跑在 isolate，期间禁用保存按钮防重复点击）
  bool _exporting = false;

  GlobalKey<CropEditorState> _editorKey = GlobalKey<CropEditorState>();
  Rect? _currentCrop;

  @override
  void initState() {
    super.initState();
    _spec = widget.spec;
    _run();
  }

  @override
  void dispose() {
    _effectsDebounce?.cancel();
    super.dispose();
  }

  /// 效果变化（滑杆松手）：250ms 防抖后在 isolate 重算预览。
  ///
  /// 防抖的意义：用户连续微调时只跑最后一次，避免堆积 isolate 任务；
  /// 序号比对再兜一层，保证界面最终一定收敛到当前滑杆值。
  void _scheduleEffects() {
    _effectsDebounce?.cancel();
    _effectsDebounce =
        Timer(const Duration(milliseconds: 250), _refreshEffects);
  }

  Future<void> _refreshEffects() async {
    final r = _result;
    if (r == null) return;
    final seq = ++_effectsSeq;
    final beauty = _beauty, clarity = _clarity;

    // 两项都为 0：直接用原合成图，不必进 isolate（拖回 0 时立刻还原）
    if (beauty <= 0 && clarity <= 0) {
      if (!mounted || seq != _effectsSeq) return;
      setState(() {
        _effectsBusy = false;
        _previewJpg = null;
      });
      return;
    }

    setState(() => _effectsBusy = true);
    Uint8List jpg;
    try {
      jpg = await compute(
        previewWorker,
        PreviewRequest(
          rgba: r.compositedRgba,
          width: r.compositedWidth,
          height: r.compositedHeight,
          faceRect: r.faceRect,
          beauty: beauty,
          clarity: clarity,
        ),
      );
    } catch (e) {
      if (mounted && seq == _effectsSeq) setState(() => _effectsBusy = false);
      return;
    }
    // 期间用户又调了滑杆 / 换了底色 → 丢弃这次结果
    if (!mounted || seq != _effectsSeq || _result != r) return;
    setState(() {
      _effectsBusy = false;
      _previewJpg = jpg;
    });
  }

  /// 换底色：**不重跑流水线**。
  ///
  /// 抠图掩码、解混后的前景色、构图框都与底色无关，重跑等于白白再做一次
  /// MODNet 推理（最贵的一步）。这里只在 isolate 里做一次 alpha 混合，
  /// 几十毫秒返回；用户已调好的取景框与效果强度全部原样保留。
  Future<void> _switchBackground(SpecBackground bg) async {
    if (widget.fixedRequirements) return;
    final r = _result;
    if (bg.name == _spec.background.name || r == null) return;
    final seq = ++_backgroundSeq;
    ++_effectsSeq;
    _effectsDebounce?.cancel();
    setState(() {
      _spec = _spec.copyWith(background: bg);
      _effectsBusy = true;
      _switchingBackground = true;
    });
    try {
      final recolored = await compute(
        recolorWorker,
        RecolorRequest(
          foreground: r.foreground,
          alpha: r.alpha,
          width: r.compositedWidth,
          height: r.compositedHeight,
          bg: Uint8List.fromList([bg.r, bg.g, bg.b]),
        ),
      );
      // 期间用户又换了色 / 重跑了流水线 → 丢弃
      if (!mounted || seq != _backgroundSeq) return;
      setState(() {
        _result = r.withBackground(recolored);
        _previewJpg = null;
      });
      // 底图换了，效果预览需按新底色重算（两项为 0 时会立即短路返回）
      await _refreshEffects();
    } catch (_) {
      // 换底失败（极端 OOM）：退回整条流水线重跑，保证界面不停在半路
      if (!mounted || seq != _backgroundSeq) return;
      setState(() => _regenerating = true);
      await _run();
      if (mounted) setState(() => _regenerating = false);
    } finally {
      if (mounted && seq == _backgroundSeq) {
        setState(() {
          _effectsBusy = false;
          _switchingBackground = false;
        });
      }
    }
  }

  Future<void> _run() async {
    setState(() {
      _error = null;
      _result = null;
      _previewJpg = null;
      _step = PipelineStep.preparing;
      _currentCrop = null;
    });
    try {
      final result = await ImagePipeline(
        onProgress: (s) {
          if (!mounted) return;
          setState(() {
            _step = s;
            _regenerating = false;
          });
        },
      ).run(widget.sourcePath, _spec,
          flipHorizontal: widget.flipHorizontal,
          beauty: _beauty,
          clarity: _clarity);
      if (!mounted) return;
      setState(() {
        _result = result;
        _previewJpg = null;
        _editorKey = GlobalKey<CropEditorState>();
      });
      // 出片已带上效果；预览图还要单独渲染一份（未裁剪的完整工作图）
      _refreshEffects();
    } on PipelineException catch (e) {
      if (mounted) setState(() => _error = Tr.of(context).pipelineError(e));
    } on PlatformException {
      // ML Kit 双通路均失败（如华为无 GMS 设备）：给可读提示而非堆栈
      if (mounted) {
        setState(() => _error = AppLocalizations.of(context).errMlkit);
      }
    } catch (e) {
      if (mounted) {
        setState(
            () => _error = AppLocalizations.of(context).processFailed('$e'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final l = AppLocalizations.of(context);
    return Theme(
        data: photoIdTheme(Brightness.dark),
        child: Builder(
            builder: (context) => Scaffold(
                backgroundColor: const Color(0xff10131a),
                appBar: AppBar(
                    backgroundColor: const Color(0xff10131a),
                    centerTitle: true,
                    title: Text(l.editTitle),
                    actions: [
                      if (result != null)
                        TextButton(
                            child: Text(
                                _showOriginal ? l.chipPreview : l.chipOriginal),
                            onPressed: () =>
                                setState(() => _showOriginal = !_showOriginal))
                    ]),
                body: SafeArea(
                    child: _error != null
                        ? _buildError(context)
                        : result == null
                            ? _buildProgress(context)
                            : _buildPreview(context, result)),
                bottomNavigationBar: result == null || _error != null
                    ? null
                    : SafeArea(
                        top: false,
                        minimum: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                        child: FilledButton(
                            style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xff155be4),
                                foregroundColor: Colors.white),
                            onPressed: _exporting ||
                                    _switchingBackground ||
                                    _showOriginal
                                ? null
                                : _goResult,
                            child: _exporting
                                ? const CircularProgressIndicator()
                                : Text(l.saveAction))))));
  }

  /// 生成最终交付 jpg（按当前裁剪框与效果强度）并进入检测/保存页。
  ///
  /// 裁剪/缩放/精修/二分压缩全在 isolate：旧版在主线程同步跑，
  /// 点「保存」瞬间会整页冻结数秒。
  Future<void> _goResult() async {
    final r = _result;
    if (r == null || _exporting || _switchingBackground) return;
    final spec = _spec;
    setState(() => _exporting = true);
    try {
      final jpg = await compute(
        deliverWorker,
        DeliveryRequest(
          rgba: r.compositedRgba,
          width: r.compositedWidth,
          height: r.compositedHeight,
          crop: _currentCrop ?? r.autoCrop,
          faceRect: r.faceRect,
          targetWidth: spec.pixelWidth,
          targetHeight: spec.pixelHeight,
          bg: Uint8List.fromList(
              [spec.background.r, spec.background.g, spec.background.b]),
          minKb: spec.minFileKb,
          maxKb: spec.maxFileKb,
          beauty: _beauty,
          clarity: _clarity,
        ),
      );
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ResultPage(
            jpgBytes: jpg,
            spec: spec,
            initialName: widget.initialName,
            onDelivered: widget.onDelivered,
            projectSource: widget.onDelivered == null ? r.originalBytes : null),
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppLocalizations.of(context).processFailed('$e'))));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// 处理中页（照片卡 + 智能制作文案 + 进度 + 取消）
  Widget _buildProgress(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 照片卡 + 扫描揭色（灰→彩，无需文字即表达处理进度）
            Card(
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                width: 160,
                height: 213,
                child: ScanRevealEffect(
                  child: Image.file(
                    File(widget.sourcePath),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.expand(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(l.processingTitle,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(l.processingDesc,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center),
            const SizedBox(height: 20),
            SizedBox(width: 180, child: SmoothProgressBar(step: _step)),
            const SizedBox(height: 12),
            Text(_regenerating
                ? l.editRegenerating
                : '${l.processingBusy} · ${Tr.of(context).step(_step)}'),
            const SizedBox(height: 8),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: l.retakeOrPick,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton.tonal(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(AppLocalizations.of(context).retakeOrPick),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _run,
                child: Text(AppLocalizations.of(context).retry),
              ),
            ],
          ),
        ),
      );

  bool _effectsOpen = false;
  Widget _buildPreview(BuildContext context, PipelineResult result) {
    final l = AppLocalizations.of(context);

    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Offstage(
                    offstage: _showOriginal,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CropEditor(
                          key: _editorKey,
                          imageBytes: _previewJpg ?? result.compositedJpg,
                          imageWidth: result.compositedWidth,
                          imageHeight: result.compositedHeight,
                          autoCrop: result.autoCrop,
                          aspect: _spec.aspect,
                          onChanged: (r) => _currentCrop = r,
                        ),
                        // 效果重算中：扫描动效表明「正在处理图片」
                        if (_effectsBusy)
                          const IgnorePointer(child: ScanOverlayEffect()),
                      ],
                    ),
                  ),
                  if (_showOriginal)
                    Image.memory(result.originalBytes, fit: BoxFit.contain),
                ],
              ),
            ),
          ),
        ),
        ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .36),
            child: SingleChildScrollView(
                child: Column(children: [
              if (_showOriginal)
                TextButton.icon(
                    onPressed: () => setState(() => _showOriginal = false),
                    icon: const Icon(Icons.visibility),
                    label: Text(l.chipPreview))
              else ...[
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                        '${_spec.pixelWidth} × ${_spec.pixelHeight} px · ${_bgLabel(_spec.background)}',
                        textAlign: TextAlign.center)),
                if (_effectsOpen)
                  _effectsBar()
                else if (widget.fixedRequirements)
                  Padding(
                      padding: const EdgeInsets.all(10),
                      child: Text(l.taskFixedRequirements,
                          textAlign: TextAlign.center))
                else
                  SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        for (final bg in idPhotoBackgrounds)
                          Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 6),
                              child: _bgSwatch(bg))
                      ])),
                Wrap(alignment: WrapAlignment.center, children: [
                  TextButton.icon(
                      onPressed: () => _editorKey.currentState?.reset(),
                      icon: const Icon(Icons.crop),
                      label: Text(l.editCropReset)),
                  TextButton.icon(
                      onPressed: () =>
                          setState(() => _effectsOpen = !_effectsOpen),
                      icon: Icon(_effectsOpen ? Icons.expand_less : Icons.tune),
                      label: Text('${l.beautyLabel} · ${l.clarityLabel}')),
                  if (!widget.fixedRequirements)
                    TextButton(
                        onPressed: _exporting
                            ? null
                            : () async {
                                final spec =
                                    await chooseKbRange(context, _spec);
                                if (mounted && spec != null) {
                                  setState(() => _spec = _spec.copyWith(
                                      minFileKb: spec.minFileKb,
                                      maxFileKb: spec.maxFileKb));
                                }
                              },
                        child: Text(_spec.minFileKb == 0 &&
                                (_spec.maxFileKb == 10240 ||
                                    _spec.maxFileKb == 0)
                            ? l.editFileSize
                            : '${_spec.minFileKb}–${_spec.maxFileKb == 0 ? "∞" : _spec.maxFileKb} KB'))
                ]),
                Text(l.editZoomHint, textAlign: TextAlign.center)
              ]
            ])))
      ],
    );
  }

  /// 效果调节区：**面部精修**与**画质清晰度**两条独立通道，均默认 0。
  ///
  /// 拆成两条是因为它们解决的是两类问题：前者针对人脸（磨皮/去皱/匀肤/
  /// 轻度瘦脸），后者针对整图观感（锐度/通透度）。混在一个滑杆里
  /// 必然互相拖累——想要皮肤更干净就会连带把整图糊掉。
  Widget _effectsBar() =>
      Builder(builder: (context) => _effectControls(context));
  Widget _effectControls(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _slider(
            icon: Icons.face_retouching_natural,
            label: l.beautyLabel,
            value: _beauty,
            onChanged: (v) => setState(() => _beauty = v),
          ),
          _slider(
            icon: Icons.auto_awesome,
            label: l.clarityLabel,
            value: _clarity,
            onChanged: (v) => setState(() => _clarity = v),
          ),
        ],
      ),
    );
  }

  Widget _slider({
    required IconData icon,
    required String label,
    required double value,
    required ValueChanged<double> onChanged,
  }) {
    return Builder(
        builder: (context) => Row(
              children: [
                Icon(icon,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurfaceVariant),
                const SizedBox(width: 6),
                SizedBox(
                  width: 52,
                  child:
                      Text(label, style: Theme.of(context).textTheme.bodySmall),
                ),
                Expanded(
                  child: Slider(
                    value: value,
                    divisions: 20,
                    // 拖动中只更新数字（不触发重算），松手后防抖再进 isolate
                    onChanged: onChanged,
                    onChangeEnd: (_) => _scheduleEffects(),
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Text('${(value * 100).round()}%',
                      style: Theme.of(context).textTheme.bodySmall),
                ),
              ],
            ));
  }

  /// 色块选底（对标行业交互：圆角色块 + 选中描边✓ + 名称）
  Widget _bgSwatch(SpecBackground bg) =>
      Builder(builder: (context) => _swatch(context, bg));
  Widget _swatch(BuildContext context, SpecBackground bg) {
    final selected = bg.name == _spec.background.name;
    return Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: widget.fixedRequirements ||
                  _exporting ||
                  (_result == null && _error == null)
              ? null
              : () => _switchBackground(bg),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Color.fromARGB(255, bg.r, bg.g, bg.b),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.outlineVariant,
                    width: selected ? 2.5 : 1,
                  ),
                ),
                child: selected
                    ? Icon(Icons.check,
                        size: 20,
                        color: bg.r > 200 && bg.g > 200
                            ? Theme.of(context).colorScheme.primary
                            : Colors.white)
                    : null,
              ),
              const SizedBox(height: 4),
              Text(_bgLabel(bg), style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
        ));
  }

  /// 底色名 → l10n（backgroundL10nKeys 映射，无键时原样展示）。
  String _bgLabel(SpecBackground bg) {
    final l = AppLocalizations.of(context);
    switch (backgroundL10nKeys[bg.name]) {
      case 'bgBlue':
        return l.bgBlue;
      case 'bgWhite':
        return l.bgWhite;
      case 'bgRed':
        return l.bgRed;
      case 'bgGray':
        return l.bgGray;
      case 'bgDarkBlue':
        return l.bgDarkBlue;
      default:
        return bg.name;
    }
  }
}
