import '../models/application_task.dart';
import '../services/application_task_store.dart';
import 'application_task_page.dart';
import 'camera_page.dart';
import 'photo_spec_picker_page.dart';
import '../widgets/photo_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_helpers.dart';
import '../models/photo_spec.dart';
import '../services/custom_spec_store.dart';
import 'photo_finder_page.dart';
import '../services/spec_library.dart';
import '../widgets/glass_surface.dart';
import 'custom_spec_page.dart';
import 'application_tasks_page.dart';
import 'photo_check_page.dart';
import 'edit_page.dart';
import 'kb_tool_page.dart';
import 'my_album_page.dart';
import 'settings_page.dart';
import 'spec_detail_page.dart';

/// 主页骨架：工作室、作品和设置。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _home = GlobalKey<_HomeTabState>();
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: [
            _HomeTab(key: _home),
            if (_tab == 1)
              const SafeArea(child: ApplicationTasksPage(embedded: true))
            else
              const SizedBox.shrink(),
            const SettingsPage(showAlbumEntry: true),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: GlassSurface(
              child: NavigationBar(
            height: 68,
            selectedIndex: _tab,
            onDestinationSelected: (i) {
              setState(() => _tab = i);
              if (i == 0) _home.currentState?._loadCustomSpecs();
            },
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home),
                label: l.studioTab,
              ),
              NavigationDestination(
                icon: const Icon(Icons.collections_outlined),
                selectedIcon: const Icon(Icons.collections),
                label: l.projectsTab,
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline),
                selectedIcon: const Icon(Icons.person),
                label: l.tabMine,
              ),
            ],
          )),
        ),
      ),
    );
  }
}

/// Main workspace. No sample tasks are inserted.
class _HomeTab extends StatefulWidget {
  const _HomeTab({super.key});

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  ApplicationTaskStore? _store;
  List<ApplicationTask> _recent = [];
  final _library = ExpansibleController();
  final _searchKey = GlobalKey();

  /// 已保存的自定义规格（首页展示，可删除）
  List<PhotoSpec> _customSpecs = [];
  Future<List<PhotoSpec>> _specsFuture = SpecLibrary.load();

  @override
  void initState() {
    super.initState();
    _loadCustomSpecs();
  }

  Future<void> _loadCustomSpecs() async {
    final list = await CustomSpecStore.load();
    if (!mounted) return;
    setState(() => _customSpecs = list);
    try {
      final store = _store ??= await ApplicationTaskStore.open();
      final tasks = await store.list();
      if (mounted) setState(() => _recent = tasks.take(2).toList());
    } catch (_) {
      if (mounted) setState(() => _recent = []);
    }
  }

  Future<void> _openTasks() async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => const ApplicationTasksPage()));
    if (mounted) await _loadCustomSpecs();
  }

  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  /// 热门区固定锚定的规格 id 关键字（学生报名照置顶）。
  static const _hotIdKeys = [
    'student',
    'one_inch',
    'two_inch',
    'cet_english',
    'gaokao',
  ];

  @override
  void dispose() {
    _library.dispose();
    _searchFocus.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFromGallery(BuildContext context, PhotoSpec spec) async {
    // imageQuality<100 才触发 image_picker 转码（Android quality=100 按字节
    // 拷贝原文件，HEIC 会原样漏入）；99 强制转 JPG 且质量损失可忽略
    try {
      final picked = await ImagePicker()
          .pickImage(source: ImageSource.gallery, imageQuality: 99);
      if (picked == null || !context.mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => EditPage(sourcePath: picked.path, spec: spec),
      ));
    } catch (e) {
      if (context.mounted) showPhotoActionError(context, e);
    }
  }

  String trSize(BuildContext context, PhotoSpec s) =>
      '${Tr.of(context).specName(s)} · ${s.pixelWidth} × ${s.pixelHeight} px';
  PhotoSpec? _selected;
  Future<void> _chooseSize() async {
    final spec = await Navigator.push<PhotoSpec>(
        context,
        MaterialPageRoute(
            builder: (_) => PhotoSpecPickerPage(initialSpec: _selected)));
    if (mounted && spec != null) setState(() => _selected = spec);
  }

  Future<void> _start(bool camera) async {
    final PhotoSpec spec;
    try {
      spec = _selected ??
          await _specsFuture
              .then((all) => all.firstWhere((s) => s.id == "one_inch"));
    } catch (e) {
      if (mounted) showPhotoActionError(context, e);
      return;
    }
    if (!mounted) return;
    if (camera) {
      await Navigator.push(
          context, MaterialPageRoute(builder: (_) => CameraPage(spec: spec)));
    } else {
      await _pickFromGallery(context, spec);
    }
    if (mounted) await _loadCustomSpecs();
  }

  /// 热门区：id 命中锚点关键字的前 5 条；无匹配则取列表前 5。
  List<PhotoSpec> _hotSpecs(List<PhotoSpec> all) {
    // 按锚点顺序各取一条（学生照锚点在最前），避免被寸照变体挤占
    final result = <PhotoSpec>[];
    for (final k in _hotIdKeys) {
      final m = all.where((s) => s.id.contains(k));
      if (m.isNotEmpty && !result.any((r) => r.id == m.first.id)) {
        result.add(m.first);
      }
    }
    return result.isNotEmpty ? result : all.take(5).toList();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SafeArea(
      child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 660),
              child: FutureBuilder<List<PhotoSpec>>(
                future: _specsFuture,
                builder: (context, snapshot) {
                  final searching = _query.trim().isNotEmpty;
                  // 学生报名照置顶进入规格流（搜索态按相关度排序，不强制置顶）
                  final all = [
                    studentPhotoSpec,
                    ...?snapshot.data
                        ?.where((s) => s.id != studentPhotoSpec.id),
                  ];
                  final query = _query.trim().toLowerCase();
                  final specs = searching
                      ? all
                          .where((s) =>
                              SpecLibrary.matches(s, query) ||
                              Tr.of(context)
                                  .specName(s)
                                  .toLowerCase()
                                  .contains(query))
                          .toList()
                      : all;
                  return ListView(
                    padding: const EdgeInsets.only(bottom: 12),
                    children: [
                      _brandHeader(context, l),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                        child: Column(
                          children: [
                            if (snapshot.hasData)
                              ListTile(
                                  key: const Key('home-size'),
                                  onTap: _chooseSize,
                                  leading: const Icon(Icons.straighten),
                                  trailing: const Icon(Icons.unfold_more),
                                  title: Text(trSize(
                                      context,
                                      _selected ??
                                          snapshot.data!.firstWhere(
                                              (s) => s.id == "one_inch")))),
                            _applicationEntries(context, l),
                            const SizedBox(height: 16),
                            _primaryGrid(context, l),
                            const SizedBox(height: 12),
                            if (_recent.isNotEmpty) ...[
                              Row(children: [
                                Expanded(
                                    child: Text(l.studioRecent,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge)),
                                TextButton(
                                    key: const Key('home-tasks'),
                                    onPressed: _openTasks,
                                    child: Text(l.studioAll))
                              ]),
                              Card(
                                  child: Column(children: [
                                for (final t in _recent)
                                  ListTile(
                                      leading: t.hasSource
                                          ? ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                              child: Image.file(
                                                  _store!.sourceFile(t),
                                                  width: 44,
                                                  height: 56,
                                                  cacheWidth: 140,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) =>
                                                      const Icon(Icons
                                                          .folder_outlined)))
                                          : const Icon(Icons.folder_outlined),
                                      title: Text(t.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis),
                                      subtitle: Text(
                                          '${t.outputs.where((o) => o.ready).length} / ${t.outputs.length} ${l.taskFilesCount}'),
                                      trailing: const Icon(Icons.chevron_right),
                                      onTap: () async {
                                        await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                                builder: (_) =>
                                                    ApplicationTaskPage(
                                                        taskId: t.id,
                                                        store: _store)));
                                        if (mounted) await _loadCustomSpecs();
                                      }),
                              ])),
                            ],
                            ListTile(
                                leading: const Icon(Icons.collections_outlined),
                                title: Text(l.homeMyAlbum),
                                onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => const MyAlbumPage())),
                                trailing: const Icon(Icons.chevron_right)),
                            const SizedBox(height: 12),
                            Card(
                                child: ExpansionTile(
                                    controller: _library,
                                    expansionAnimationStyle:
                                        AnimationStyle.noAnimation,
                                    maintainState: true,
                                    leading: const Icon(Icons.tune),
                                    title: Text(l.studioMore),
                                    children: [
                                  _secondaryTools(context, l),
                                  if (_customSpecs.isNotEmpty)
                                    _customSpecsSection(context, l),
                                  const SizedBox(height: 16),
                                  if (snapshot.hasError) ...[
                                    Text(l.loadFailed),
                                    TextButton(
                                      onPressed: () => setState(() =>
                                          _specsFuture = SpecLibrary.load()),
                                      child: Text(l.retry),
                                    ),
                                  ],
                                  if (searching &&
                                      specs.isEmpty &&
                                      snapshot.connectionState ==
                                          ConnectionState.done)
                                    Text(l.homeNoResults),
                                  TextField(
                                    focusNode: _searchFocus,
                                    key: _searchKey,
                                    controller: _searchCtrl,
                                    onChanged: (v) =>
                                        setState(() => _query = v),
                                    decoration: InputDecoration(
                                      hintText: l.homeSearchHint,
                                      prefixIcon: const Icon(Icons.search),
                                      isDense: true,
                                      border: const OutlineInputBorder(),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  if (!searching) ...[
                                    _hotHeader(l),
                                    ..._hotSpecs(specs)
                                        .map((s) => _specCard(context, s)),
                                    _allSpecsExpansion(context, l, specs),
                                  ] else
                                    ...specs.map((s) => _specCard(context, s)),
                                ])),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ))),
    );
  }

  // ── 区块 ─────────────────────────────────────────────────────────

  Widget _brandHeader(BuildContext context, AppLocalizations l) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 0),
      child: Row(children: [
        Expanded(
            child: Text('PhotoID Studio',
                style: Theme.of(context).textTheme.headlineMedium)),
        IconButton.filledTonal(
            tooltip: l.homeSearchHint,
            icon: const Icon(Icons.search),
            onPressed: () async {
              _library.expand();
              await WidgetsBinding.instance.endOfFrame;
              if (!context.mounted || _searchKey.currentContext == null) return;
              await Scrollable.ensureVisible(_searchKey.currentContext!,
                  duration: const Duration(milliseconds: 250), alignment: .15);
              if (context.mounted) {
                FocusScope.of(context).requestFocus(_searchFocus);
              }
            })
      ]));
  final _searchFocus = FocusNode();

  Widget _print(bool front) => Transform.rotate(
      angle: front ? .14 : -.17,
      child: Container(
          width: 78,
          height: 102,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x33142951),
                    blurRadius: 14,
                    offset: Offset(0, 6))
              ],
              color: Colors.white),
          padding: const EdgeInsets.all(3),
          child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Transform.scale(
                  scale: 2.04,
                  alignment: front ? Alignment.topLeft : Alignment.bottomLeft,
                  child: Image.asset('assets/studio.png',
                      fit: BoxFit.cover,
                      cacheWidth: 640,
                      excludeFromSemantics: true,
                      alignment: const Alignment(-.55, 0))))));

  Widget _applicationEntries(BuildContext context, AppLocalizations l) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 20;
    Widget entry(bool camera) => FilledButton.tonalIcon(
        style: FilledButton.styleFrom(
            backgroundColor: theme.cardTheme.color,
            foregroundColor: theme.colorScheme.primary,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
        onPressed: () => _start(camera),
        icon: Icon(camera ? Icons.photo_camera_outlined : Icons.image_outlined),
        label: Text(camera ? l.chooseCamera : l.studioManual));
    return LayoutBuilder(builder: (context, bounds) {
      final stackButtons = largeText || bounds.maxWidth < 280;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
            padding: EdgeInsets.all(bounds.maxWidth < 330 ? 14 : 18),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? const [Color(0xff172e4d), Color(0xff2c4165)]
                        : const [
                            Color(0xffe5f3ff),
                            Color(0xffc0dcff),
                            Color(0xffd9dcff)
                          ])),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(builder: (context, card) {
                    final vertical = largeText || card.maxWidth < 236;
                    final width = (card.maxWidth * .42).clamp(90.0, 139.0);
                    final photos = SizedBox(
                        key: const Key('studio-portraits'),
                        width: width,
                        child: FittedBox(
                            child: SizedBox(
                                width: 139,
                                height: 116,
                                child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Positioned(
                                          left: 12, child: _print(false)),
                                      Positioned(right: 10, child: _print(true))
                                    ]))));
                    final copy = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.finderTitle,
                              style: theme.textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Text(l.studioFind, style: theme.textTheme.bodyLarge)
                        ]);
                    if (vertical) {
                      return Column(
                          children: [photos, const SizedBox(height: 8), copy]);
                    }
                    return Row(children: [
                      Expanded(child: copy),
                      const SizedBox(width: 6),
                      photos
                    ]);
                  }),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                      key: const Key('home-photo-finder'),
                      onPressed: () async {
                        await Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    PhotoFinderPage(initialSpec: _selected)));
                        if (mounted) await _loadCustomSpecs();
                      },
                      icon: const Icon(Icons.center_focus_strong),
                      label: Text(l.studioStart))
                ])),
        const SizedBox(height: 12),
        if (stackButtons) ...[
          entry(false),
          const SizedBox(height: 8),
          entry(true)
        ] else
          Row(children: [
            Expanded(child: entry(false)),
            const SizedBox(width: 12),
            Expanded(child: entry(true))
          ])
      ]);
    });
  }

  Widget _primaryGrid(BuildContext context, AppLocalizations l) {
    final theme = Theme.of(context);
    final items = <(IconData, String, VoidCallback)>[
      (Icons.straighten, l.studioSize, _chooseSize),
      (Icons.palette_outlined, l.homeChangeBg, () => _start(false)),
      (
        Icons.compress,
        l.homeChangeKb,
        () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const KbToolPage()))
      ),
      (
        Icons.fact_check_outlined,
        l.studioCheck,
        () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => PhotoCheckPage(initialSpec: _selected)))
      )
    ];
    return LayoutBuilder(builder: (context, c) {
      final count = MediaQuery.textScalerOf(context).scale(14) > 18 ? 2 : 4;
      return Wrap(runSpacing: 12, children: [
        for (final (icon, label, action) in items)
          SizedBox(
              width: c.maxWidth / count,
              child: InkWell(
                  key: icon == Icons.fact_check_outlined
                      ? const Key('home-check')
                      : null,
                  onTap: action,
                  borderRadius: BorderRadius.circular(16),
                  child: Column(children: [
                    Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                            color: theme.cardTheme.color,
                            borderRadius: BorderRadius.circular(18)),
                        child: Icon(icon, color: theme.colorScheme.primary)),
                    const SizedBox(height: 6),
                    Text(label,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelLarge)
                  ])))
      ]);
    });
  }

  /// 次级小工具：自定义规格（保持精简，只放真实存在的功能）。
  Widget _secondaryTools(BuildContext context, AppLocalizations l) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const CustomSpecPage(),
            ));
            _loadCustomSpecs();
          },
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              Container(
                  width: 44,
                  height: 52,
                  decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12)),
                  child: Icon(Icons.tune,
                      color: Theme.of(context).colorScheme.primary)),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(l.homeCustomSpec,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(l.homeCustomDesc,
                        style: Theme.of(context).textTheme.bodySmall),
                  ])),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_rounded, size: 20),
            ]),
          ),
        ),
      );

  /// 已保存自定义规格：点按进入详情，长按删除
  Widget _customSpecsSection(BuildContext context, AppLocalizations l) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.homeCustomSaved,
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final spec in _customSpecs)
                  InputChip(
                    label: Text(
                        '${spec.name} ${spec.pixelWidth}×${spec.pixelHeight}'),
                    onPressed: () =>
                        Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => SpecDetailPage(spec: spec),
                    )),
                    onDeleted: () => _confirmDeleteCustom(spec),
                    deleteIcon: const Icon(Icons.close, size: 16),
                  ),
              ],
            ),
          ],
        ),
      );

  Future<void> _confirmDeleteCustom(PhotoSpec spec) async {
    final l = AppLocalizations.of(context);
    final ok = await showAdaptiveDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog.adaptive(
        title: Text(l.customDeleteTitle),
        content: Text(l.customDeleteConfirm(spec.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.dialogCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l.customDelete),
          ),
        ],
      ),
    );
    if (ok == true) {
      await CustomSpecStore.delete(spec.id);
      _loadCustomSpecs();
    }
  }

  Widget _hotHeader(AppLocalizations l) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            Expanded(
                child: Text(l.hotNow,
                    style: Theme.of(context).textTheme.titleMedium)),
          ],
        ),
      );

  /// 热门/全部规格卡片（对标参考图的留白卡片样式）。
  Widget _specCard(BuildContext context, PhotoSpec spec) {
    final tr = Tr.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Text(tr.specName(spec)),
        subtitle: Text('${spec.pixelWidth} × ${spec.pixelHeight} px'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => SpecDetailPage(spec: spec),
        )),
      ),
    );
  }

  /// 全部规格：默认折叠。
  Widget _allSpecsExpansion(
          BuildContext context, AppLocalizations l, List<PhotoSpec> specs) =>
      Card(
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        child: ExpansionTile(
          title: Text('${l.homeAllSpecs} (${specs.length})'),
          children: specs.map((s) => _specCard(context, s)).toList(),
        ),
      );
}
