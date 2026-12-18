import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:shared_preferences/shared_preferences.dart';

const teal = Color(0xFF4F7396); // آبی اصلی
const pastels = [Color(0xFFCFE3F6), Color(0xFFF2E8B6), Color(0xFFA9C9E8), Color(0xFFE6DFC8), Color(0xFFD3DDE6)];
const cream = Color(0xFFFBF6E2), maroon = Color(0xFF8A3B3B);
const ink = Color(0xFF1B1B1B);
const strong = [Color(0xFF4F7396), Color(0xFFC9A93A), Color(0xFF2F6FA8), Color(0xFF9A8B5E), Color(0xFF6B7F92)];
const taskColor = Color(0xFF8A6D3B);

class Ev {
  const Ev(this.start, this.end, this.icon, this.title, this.sub, this.color, this.onTap);
  final int? start, end;
  final IconData icon;
  final String title, sub;
  final Color color;
  final VoidCallback? onTap;
}

// ذخیره‌ی محلی (در مرحله‌ی ۲ با دیتابیس جایگزین می‌شود)
bool jalali = true, fa = true, dark = false, remindClass = true, remindTask = true;
List<Map<String, dynamic>> courses = [], tasks = [], sessions = [], notes = [];
List<Map<String, dynamic>> terms = []; // ترم‌های آرشیوشده
String termName = '';
List<Map<String, dynamic>> voices = []; // مشخصات صداها؛ خود صدا جدا ذخیره می‌شود
String tr(String f, String e) => fa ? f : e;

Future<void> save() async {
  final p = await SharedPreferences.getInstance();
  await p.setString('studymate', jsonEncode({'fa': fa, 'jalali': jalali, 'dark': dark, 'remindClass': remindClass, 'remindTask': remindTask, 'courses': courses, 'tasks': tasks, 'sessions': sessions, 'notes': notes, 'terms': terms, 'termName': termName, 'voices': voices}));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final raw = (await SharedPreferences.getInstance()).getString('studymate');
  if (raw != null) {
    final d = jsonDecode(raw);
    fa = d['fa'];
    dark = d['dark'];
    jalali = d['jalali'] ?? true;
    remindClass = d['remindClass'] ?? true;
    remindTask = d['remindTask'] ?? true;
    courses = List<Map<String, dynamic>>.from(d['courses']);
    tasks = List<Map<String, dynamic>>.from(d['tasks']);
    sessions = List<Map<String, dynamic>>.from(d['sessions'] ?? []);
    notes = List<Map<String, dynamic>>.from(d['notes'] ?? []);
    terms = List<Map<String, dynamic>>.from(d['terms'] ?? []);
    termName = d['termName'] ?? '';
    voices = List<Map<String, dynamic>>.from(d['voices'] ?? []);
  }
  runApp(const App());
}

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  int tab = 0;
  bool splash = true;
  String? openCourse;
  bool weekly = false;
  Timer? minute;

  @override
  void initState() {
    super.initState();
    player.onPlayerComplete.listen((_) => setState(() => playing = null));
    // هر ۳۰ ثانیه یادآور کلاس‌ها تازه می‌شود
    minute = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => splash = false);
    });
  }

  // (فارسی، انگلیسی، آیکون)
  static const pages = [
    ('خانه', 'Dashboard', Icons.home_outlined),
    ('درس‌ها', 'Courses', Icons.menu_book_outlined),
    ('تکالیف', 'Assignments', Icons.task_alt),
    ('امتحانات', 'Exams', Icons.school_outlined),
    ('تقویم', 'Calendar', Icons.calendar_month_outlined),
    ('جزوه‌ها', 'Notes', Icons.sticky_note_2_outlined),
    ('یادداشت صوتی', 'Voice Notes', Icons.mic_none),
    ('تایمر مطالعه', 'Study Timer', Icons.timer_outlined),
    ('آمار', 'Statistics', Icons.bar_chart),
    ('ترم‌ها', 'Semesters', Icons.layers_outlined),
    ('تنظیمات', 'Settings', Icons.settings_outlined),
  ];
  static const bar = [0, 1, 2, 3, 7];
  String pageName(int i) => tr(pages[i].$1, pages[i].$2);
  bool onlyOpen = true;

  void change(VoidCallback f) {
    setState(f);
    save();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: teal, brightness: dark ? Brightness.dark : Brightness.light).copyWith(
          surfaceContainerHigh: dark ? const Color(0xFF40262A) : const Color(0xFFFFFDF4),
          surfaceContainer: dark ? const Color(0xFF40262A) : const Color(0xFFFFFDF4),
        ),
        scaffoldBackgroundColor: dark ? const Color(0xFF2B1517) : cream,
        appBarTheme: AppBarTheme(backgroundColor: dark ? const Color(0xFF2B1517) : cream, elevation: 0),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: dark ? const Color(0xFF40262A) : const Color(0xFFFFFDF4),
          indicatorColor: dark ? teal : pastels[0],
        ),
      ),
      builder: (_, child) => Directionality(textDirection: fa ? TextDirection.rtl : TextDirection.ltr, child: child!),
      home: Builder(builder: (context) {
        if (splash) {
          return const Scaffold(
            backgroundColor: teal,
            body: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.auto_stories, size: 72, color: cream),
                SizedBox(height: 12),
                Text('StudyMate', style: TextStyle(fontSize: 30, color: Colors.white, fontWeight: FontWeight.bold)),
              ]),
            ),
          );
        }
        final wide = MediaQuery.sizeOf(context).width >= 800;
        final body = Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(key: ValueKey(tab), padding: const EdgeInsets.fromLTRB(18, 16, 18, 90), children: [...reminders(context), ...page(context)]),
          ),
        );
        return Scaffold(
          body: SafeArea(
            child: wide ? Row(children: [sidebar(), Expanded(child: body)]) : body,
          ),
          floatingActionButton: (tab == 1 && openCourse == null) || tab == 2 || tab == 5
              ? FloatingActionButton(
                  backgroundColor: teal,
                  foregroundColor: Colors.white,
                  onPressed: () => tab == 1
                      ? editCourse(context)
                      : tab == 2
                          ? editTask(context)
                          : openNote(context),
                  child: const Icon(Icons.add))
              : null,
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: bar.contains(tab) ? bar.indexOf(tab) : bar.length,
                  onDestinationSelected: (i) => setState(() { openCourse = null; tab = i < bar.length ? bar[i] : 11; }),
                  destinations: [
                    for (final i in bar)
                      NavigationDestination(
                          icon: Icon(pages[i].$3), label: i == 7 ? tr('تایمر', 'Timer') : i == 0 ? tr('خانه', 'Home') : i == 2 ? tr('تکالیف', 'Tasks') : pageName(i)),
                    NavigationDestination(icon: const Icon(Icons.grid_view), label: tr('بیشتر', 'More')),
                  ],
                ),
        );
      }),
    );
  }

  Widget sidebar() => Container(
        width: 230,
        color: teal,
        child: ListView(padding: const EdgeInsets.all(12), children: [
          const Padding(
              padding: EdgeInsets.all(12),
              child: Text('StudyMate', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold))),
          for (var i = 0; i < pages.length; i++)
            Material(
              color: tab == i ? pastels[0] : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              child: ListTile(
                dense: true,
                leading: Icon(pages[i].$3, color: tab == i ? ink : Colors.white),
                title: Text(pageName(i), style: TextStyle(color: tab == i ? ink : Colors.white)),
                onTap: () => setState(() { openCourse = null; tab = i; }),
              ),
            ),
        ]),
      );

  List<Widget> page(BuildContext context) {
    if (tab == 0) return home(context);
    if (tab == 1) {
      final found = courses.where((c) => c['id'] == openCourse);
      return found.isEmpty ? courseList(context) : courseDetails(context, found.first);
    }
    if (tab == 2) return taskList(context);
    if (tab == 3) return examList(context);
    if (tab == 4) return calendar(context);
    if (tab == 5) return noteList(context);
    if (tab == 6) return voicePage(context);
    if (tab == 7) return timerPage();
    if (tab == 8) return statsPage(context);
    if (tab == 9) return termPage(context);
    if (tab == 10) {
      return [
        title(pageName(10)),
        card(SwitchListTile(
            title: Text(tr('تم تاریک', 'Dark mode')), value: dark, onChanged: (v) => change(() => dark = v))),
        card(SwitchListTile(
            title: Text(tr('یادآور کلاس', 'Class reminders')), value: remindClass, onChanged: (v) => change(() => remindClass = v))),
        card(SwitchListTile(
            title: Text(tr('یادآور ددلاین تکالیف', 'Deadline reminders')), value: remindTask, onChanged: (v) => change(() => remindTask = v))),
        card(SwitchListTile(
            title: Text(tr('تقویم شمسی', 'Persian (Jalali) calendar')), value: jalali, onChanged: (v) => change(() => jalali = v))),
        card(SwitchListTile(title: const Text('English'), value: !fa, onChanged: (v) => change(() => fa = !v))),
        ...dataTools(context),
        card(Text(tr('StudyMate، برنامه‌ریز تحصیلی آفلاین', 'StudyMate, an offline study planner')), color: pastels[1]),
      ];
    }
    if (tab == 11) {
      Widget item(int i) => card(
            Row(children: [
              CircleAvatar(backgroundColor: pastels[0], child: Icon(pages[i].$3, color: ink)),
              const SizedBox(width: 14),
              Expanded(child: Text(pageName(i), style: const TextStyle(fontSize: 16))),
              const Icon(Icons.chevron_right),
            ]),
            onTap: () => setState(() { openCourse = null; tab = i; }),
          );
      return [
        title(tr('یادداشت‌ها', 'Notes')),
        item(5),
        item(6),
        title(tr('برنامه و پیشرفت', 'Plan and progress')),
        item(4),
        item(8),
        item(9),
        title(tr('برنامه', 'App')),
        item(10),
      ];
    }
    return [
      title(pageName(tab)),
      card(
        SizedBox(
          height: 200,
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(pages[tab].$3, size: 56),
              const SizedBox(height: 10),
              Text(tr('این صفحه در مرحله‌ی بعد ساخته می‌شود', 'Coming in a later phase')),
            ]),
          ),
        ),
        color: pastels[tab % pastels.length],
      ),
    ];
  }

  Widget weekStrip() {
    final now = DateTime.now();
    final open = tasks.where((t) => t['done'] != true);
    final counts = [for (var i = 0; i < 7; i++) open.where((t) => daysLeft(t) == i).length];
    const short = ['د', 'س', 'چ', 'پ', 'ج', 'ش', 'ی'];
    const en = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
    return card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(tr('هفته‌ی پیش رو', 'Week ahead'), style: const TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Column(children: [
              Container(
                width: 16,
                height: 14 + 14.0 * counts[i].clamp(0, 4),
                decoration: BoxDecoration(
                    color: counts[i] == 0 ? pastels[2] : pastels[1], borderRadius: BorderRadius.circular(8)),
              ),
              const SizedBox(height: 8),
              CircleAvatar(
                radius: 15,
                backgroundColor: i == 0 ? teal : Colors.transparent,
                child: Text((fa ? short : en)[(now.weekday - 1 + i) % 7],
                    style: TextStyle(fontSize: 12, color: i == 0 || dark ? Colors.white : ink)),
              ),
            ]),
          ),
      ]),
    ]));
  }

  Widget card(Widget child, {Color? color, VoidCallback? onTap}) {
    final c = color ?? (dark ? const Color(0xFF40262A) : const Color(0xFFFFFDF4));
    final text = color == null ? (dark ? Colors.white : ink) : (color == teal ? Colors.white : ink);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: c,
        borderRadius: BorderRadius.circular(26),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: IconTheme(
              data: IconThemeData(color: text),
              child: DefaultTextStyle.merge(style: TextStyle(color: text), child: child),
            ),
          ),
        ),
      ),
    );
  }

  Widget title(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 10),
      child: Row(children: [
        Container(width: 5, height: 20, decoration: BoxDecoration(color: teal, borderRadius: BorderRadius.circular(4))),
        const SizedBox(width: 8),
        Expanded(child: Text(s, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold))),
      ]));

  Widget big(String label, IconData icon, Color color, VoidCallback onTap) => Expanded(
        child: card(
          SizedBox(
            height: 80,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 34),
              const Spacer(),
              Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
            ]),
          ),
          color: color,
          onTap: onTap,
        ),
      );

  String dateText(String iso) {
    final d = DateTime.parse(iso);
    if (!jalali) return '${d.year}/${d.month}/${d.day}';
    final j = Jalali.fromDateTime(d).formatter;
    return '${j.d} ${j.mN}';
  }

  int daysLeft(Map t) {
    final d = DateTime.parse(t['due']), n = DateTime.now();
    return DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
  }

  String courseName(String? id) =>
      courses.where((c) => c['id'] == id).map((c) => c['name'] as String).firstOrNull ?? tr('بدون درس', 'No course');

  List<Map<String, dynamic>> get sortedTasks => [...tasks]..sort((a, b) => '${(a['due'] as String).substring(0, 10)} ${a['time'] ?? ''}'
          .compareTo('${(b['due'] as String).substring(0, 10)} ${b['time'] ?? ''}'));

  Widget taskCard(BuildContext context, Map<String, dynamic> t) {
    final left = daysLeft(t), done = t['done'] == true;
    final when = done
        ? tr('انجام شد', 'Done')
        : left < 0
            ? tr('عقب‌افتاده', 'Overdue')
            : left == 0
                ? tr('امروز', 'Today')
                : tr('$left روز مانده', '$left days left');
    return card(
      Row(children: [
        IconButton(
            icon: Icon(done ? Icons.check_circle : Icons.circle_outlined),
            onPressed: () => change(() => t['done'] = !done)),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t['title'],
                style: TextStyle(fontWeight: FontWeight.bold, decoration: done ? TextDecoration.lineThrough : null)),
            Text('${courseName(t['course'])} · ${dateText(t['due'])} ${t['time'] ?? ''} · $when',
                style: const TextStyle(fontSize: 12)),
            if (!done && t['doing'] == true) Text(tr(' در حال انجام', ' In progress'), style: const TextStyle(fontSize: 12)),
            if ((t['desc'] ?? '') != '')
              Text(t['desc'], maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
            if (((t['checks'] ?? []) as List).isNotEmpty)
              Text('${tr('چک‌لیست', 'Checklist')} ${(t['checks'] as List).where((c) => c['done'] == true).length}/${(t['checks'] as List).length}',
                  style: const TextStyle(fontSize: 12)),
          ]),
        ),
        if (t['high'] == true) const Icon(Icons.flag, color: maroon),
        IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => change(() => tasks.remove(t))),
      ]),
      onTap: () => editTask(context, t),
    );
  }

  Widget statTile(IconData icon, int value, String label, int color) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: pastels[color], borderRadius: BorderRadius.circular(22)),
          child: Column(children: [
            Icon(icon, color: ink),
            const SizedBox(height: 6),
            Text('$value', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: ink)),
            Text(label, style: const TextStyle(fontSize: 12, color: ink)),
          ]),
        ),
      );

  // دکمه‌ی بزرگ و گرافیکی ثبت تکلیف، بالای صفحه
  Widget newTaskBanner(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: () => editTask(context),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF3B5B7C), Color(0xFF6A90B5)]),
              borderRadius: BorderRadius.circular(26),
              boxShadow: [BoxShadow(color: teal.withAlpha(70), blurRadius: 20, offset: const Offset(0, 8))],
            ),
            child: Row(children: [
              CircleAvatar(radius: 26, backgroundColor: Colors.white24, child: const Icon(Icons.edit_note, color: Colors.white, size: 30)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('تکلیف جدید', 'New task'), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  Text(tr('عنوان، ددلاین و اولویت را ثبت کن', 'Add a title, deadline and priority'),
                      style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ]),
              ),
              const CircleAvatar(radius: 18, backgroundColor: Color(0xFFF2E8B6), child: Icon(Icons.add, color: ink)),
            ]),
          ),
        ),
      );

  List<Widget> home(BuildContext context) {
    final open = sortedTasks.where((t) => t['done'] != true).toList();
    return [
      Row(children: [
        const CircleAvatar(radius: 24, backgroundColor: Color(0xFFCFE3F6), child: Icon(Icons.auto_stories, color: ink)),
        const SizedBox(width: 12),
        Expanded(
            child: Text(tr('سلام\nامروز چی بخونیم؟', 'Hello\nReady to study?'),
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold))),
        TextButton(onPressed: () => change(() => fa = !fa), child: Text(fa ? 'EN' : 'فا')),
        IconButton(
            icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: () => change(() => dark = !dark)),
      ]),
      const SizedBox(height: 16),
      newTaskBanner(context),
      Row(children: [
        statTile(Icons.pending_actions, open.length, tr('انجام‌نشده', 'Open'), 1),
        statTile(Icons.warning_amber_rounded, open.where((t) => daysLeft(t) < 0).length, tr('عقب‌افتاده', 'Overdue'), 0),
        statTile(Icons.menu_book_outlined, courses.length, tr('درس', 'Courses'), 2),
      ]),
      const SizedBox(height: 14),
      calendarCard(),
      ...timeline(context),
      ...upcomingExams(context),
      title(tr('ددلاین‌های نزدیک', 'Upcoming deadlines')),
      if (open.isEmpty) card(Text(tr('تکلیف انجام‌نشده‌ای نداری', 'Nothing due')), color: pastels[1]),
      for (final t in open.take(3)) taskCard(context, t),
    ];
  }

  Widget courseCard(BuildContext context, Map<String, dynamic> c) => card(
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Text([c['prof'], schedule(c), c['room']].where((x) => x != '').join(' · '),
                  style: const TextStyle(fontSize: 12)),
              Text(
                  tr('${tasks.where((t) => t['course'] == c['id'] && t['done'] != true).length} تکلیف انجام‌نشده',
                      '${tasks.where((t) => t['course'] == c['id'] && t['done'] != true).length} open tasks'),
                  style: const TextStyle(fontSize: 12)),
            ]),
          ),
          IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => change(() => courses.remove(c))),
        ]),
        color: pastels[c['color']],
        onTap: () => setState(() { tab = 1; openCourse = c['id']; }),
      );

  List<Widget> courseList(BuildContext context) => [
        title(tr('درس‌های من', 'My courses')),
        Wrap(spacing: 8, children: [
          ChoiceChip(label: Text(tr('درس‌ها', 'Courses')), selected: !weekly, onSelected: (_) => setState(() => weekly = false)),
          ChoiceChip(label: Text(tr('برنامه‌ی هفتگی', 'Weekly plan')), selected: weekly, onSelected: (_) => setState(() => weekly = true)),
        ]),
        const SizedBox(height: 12),
        if (courses.isEmpty) card(Text(tr('با + اولین درس را اضافه کن', 'Tap + to add a course'))),
        if (weekly) ...weekPlan() else for (final c in sortedCourses) courseCard(context, c),
      ];

  List<Widget> taskList(BuildContext context) => [
        title(tr('تکالیف', 'Assignments')),
        Wrap(spacing: 8, children: [
          ChoiceChip(label: Text(tr('انجام‌نشده', 'Open')), selected: onlyOpen, onSelected: (_) => setState(() => onlyOpen = true)),
          ChoiceChip(label: Text(tr('همه', 'All')), selected: !onlyOpen, onSelected: (_) => setState(() => onlyOpen = false)),
        ]),
        const SizedBox(height: 12),
        for (final t in sortedTasks.where((t) => !onlyOpen || t['done'] != true)) taskCard(context, t),
      ];

  Widget input(TextEditingController c, String label) =>
      TextField(controller: c, decoration: InputDecoration(labelText: label));

  Future<bool> dialog(BuildContext context, String head, List<Widget> Function(StateSetter) body) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, set) => AlertDialog(
            title: Text(head),
            content: SizedBox(
                width: 400,
                child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: body(set)))),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('لغو', 'Cancel'))),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('ذخیره', 'Save'))),
            ],
          ),
        ),
      ) ??
      false;

  Future<void> editCourse(BuildContext context, [Map<String, dynamic>? old]) async {
    final name = TextEditingController(text: old?['name']),
        prof = TextEditingController(text: old?['prof']),
        room = TextEditingController(text: old?['room']);
    final days = Set<int>.from(old?['days'] ?? []);
    final times = <String, String>{for (final d in days) '$d': timeOf(old!, d)};
    final ends = <String, String>{for (final d in days) '$d': endOf(old!, d)};
    var remind = old?['remind'] != false;
    var color = (old?['color'] ?? courses.length % pastels.length) as int;
    const week = [6, 7, 1, 2, 3, 4, 5];
    final names = fa ? ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'] : ['Sa', 'Su', 'Mo', 'Tu', 'We', 'Th', 'Fr'];
    final ok = await dialog(context, tr('درس', 'Course'), (set) => [
          input(name, tr('نام درس', 'Course name')),
          input(prof, tr('نام استاد', 'Professor')),
          input(room, tr('محل کلاس', 'Location')),
          const SizedBox(height: 10),
          Wrap(spacing: 4, children: [
            for (var i = 0; i < 7; i++)
              FilterChip(
                  label: Text(names[i]),
                  selected: days.contains(week[i]),
                  onSelected: (v) => set(() => v ? days.add(week[i]) : days.remove(week[i]))),
          ]),
          for (var i = 0; i < 7; i++)
            if (days.contains(week[i]))
              Row(children: [
                SizedBox(width: 44, child: Text(names[i])),
                for (final (k, label) in [(times, tr('شروع', 'Start')), (ends, tr('پایان', 'End'))])
                  Expanded(
                    child: TextButton.icon(
                        icon: const Icon(Icons.schedule, size: 16),
                        label: Text((k['${week[i]}'] ?? '') == '' ? label : k['${week[i]}']!),
                        onPressed: () async {
                          final t = await showTimePicker(
                              context: context, initialTime: const TimeOfDay(hour: 8, minute: 0));
                          if (t != null) {
                            set(() => k['${week[i]}'] =
                                '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                          }
                        }),
                  ),
              ]),
          SwitchListTile(
              title: Text(tr('یادآور کلاس', 'Class reminder')), value: remind, onChanged: (v) => set(() => remind = v)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            for (var i = 0; i < pastels.length; i++)
              GestureDetector(
                  onTap: () => set(() => color = i),
                  child: CircleAvatar(
                      backgroundColor: pastels[i], child: color == i ? const Icon(Icons.check, color: ink) : null)),
          ]),
        ]);
    if (!ok || name.text.trim().isEmpty) return;
    change(() {
      final c = old ?? <String, dynamic>{'id': DateTime.now().toIso8601String()};
      c.addAll({'name': name.text.trim(), 'prof': prof.text, 'times': times, 'ends': ends, 'remind': remind, 'room': room.text, 'days': days.toList(), 'color': color});
      if (old == null) courses.add(c);
    });
  }

  Future<void> editTask(BuildContext context, [Map<String, dynamic>? old]) async {
    final head = TextEditingController(text: old?['title']), desc = TextEditingController(text: old?['desc']);
    var due = old == null ? DateTime.now() : DateTime.parse(old['due']);
    String? course = old?['course'];
    String time = old?['time'] ?? '';
    int priority = old?['priority'] ?? (old?['high'] == true ? 2 : 1);
    int status = old?['done'] == true ? 2 : old?['doing'] == true ? 1 : 0;
    // کپی، تا با «لغو» تغییرات اعمال نشود
    final checks = [for (final c in (old?['checks'] ?? [])) Map<String, dynamic>.from(c)];
    final ok = await dialog(context, tr('تکلیف', 'Assignment'), (set) => [
          input(head, tr('عنوان', 'Title')),
          TextField(controller: desc, maxLines: 3, decoration: InputDecoration(labelText: tr('توضیحات', 'Description'))),
          const SizedBox(height: 10),
          Wrap(spacing: 6, children: [
            for (final c in courses)
              ChoiceChip(label: Text(c['name']), selected: course == c['id'], onSelected: (_) => set(() => course = c['id'])),
          ]),
          Wrap(children: [
            TextButton.icon(
                icon: const Icon(Icons.event),
                label: Text(dateText(due.toIso8601String())),
                onPressed: () async {
                  final d = await pickDate(context, due);
                  if (d != null) set(() => due = d);
                }),
            TextButton.icon(
                icon: const Icon(Icons.schedule),
                label: Text(time == '' ? tr('ساعت تحویل', 'Due time') : time),
                onPressed: () async {
                  final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 23, minute: 59));
                  if (t != null) {
                    set(() => time = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                  }
                }),
          ]),
          Text(tr('اولویت', 'Priority')),
          Wrap(spacing: 6, children: [
            for (final (i, label) in [tr('کم', 'Low'), tr('متوسط', 'Medium'), tr('زیاد', 'High')].indexed)
              ChoiceChip(label: Text(label), selected: priority == i, onSelected: (_) => set(() => priority = i)),
          ]),
          const SizedBox(height: 8),
          Text(tr('وضعیت', 'Status')),
          Wrap(spacing: 6, children: [
            for (final (i, label)
                in [tr('شروع‌نشده', 'Not started'), tr('در حال انجام', 'In progress'), tr('انجام‌شده', 'Completed')].indexed)
              ChoiceChip(label: Text(label), selected: status == i, onSelected: (_) => set(() => status = i)),
          ]),
          for (final c in checks)
            Row(key: ObjectKey(c), children: [
              Checkbox(value: c['done'], onChanged: (v) => set(() => c['done'] = v)),
              Expanded(
                  child: TextFormField(
                      initialValue: c['text'],
                      decoration: InputDecoration(hintText: tr('مورد', 'Item')),
                      onChanged: (v) => c['text'] = v)),
              IconButton(icon: const Icon(Icons.close, size: 16), onPressed: () => set(() => checks.remove(c))),
            ]),
          TextButton.icon(
              icon: const Icon(Icons.add),
              label: Text(tr('مورد چک‌لیست', 'Checklist item')),
              onPressed: () => set(() => checks.add({'text': '', 'done': false}))),
        ]);
    if (!ok || head.text.trim().isEmpty) return;
    change(() {
      final t = old ?? <String, dynamic>{};
      t.addAll({
        'title': head.text.trim(),
        'desc': desc.text.trim(),
        'course': course,
        'due': due.toIso8601String(),
        'time': time,
        'priority': priority,
        'high': priority == 2,
        'done': status == 2,
        'doing': status == 1,
        'checks': checks,
      });
      if (old == null) tasks.add(t);
    });
  }

  // ---------- امتحانات ----------
  List<Widget> examList(BuildContext context) {
    String key(Map c) => c['exam']?['date'] ?? '9999';
    final list = [...courses]..sort((a, b) => key(a).compareTo(key(b)));
    return [
      title(pageName(3)),
      if (list.isEmpty) card(Text(tr('اول از صفحه‌ی درس‌ها یک درس اضافه کن', 'Add a course first'))),
      for (final c in list)
        card(
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c['name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                if (c['exam'] == null)
                  Text(tr('امتحانی ثبت نشده، برای افزودن لمس کن', 'No exam, tap to add'),
                      style: const TextStyle(fontSize: 12))
                else ...[
                  Text('${dateText(c['exam']['date'])} · ${c['exam']['time']} · ${c['exam']['room']}',
                      style: const TextStyle(fontSize: 12)),
                  Text(countdown(c['exam']['date']), style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ]),
            ),
            if (c['exam'] != null)
              IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => change(() => c.remove('exam'))),
          ]),
          color: pastels[c['color']],
          onTap: () => editExam(context, c),
        ),
    ];
  }

  String countdown(String date) {
    final n = daysLeft({'due': date});
    if (n < 0) return tr('برگزار شد', 'Finished');
    if (n == 0) return tr('امروز است!', 'Today!');
    return tr('$n روز مانده', '$n days left');
  }

  Future<void> editExam(BuildContext context, Map<String, dynamic> c) async {
    final old = c['exam'];
    var date = old == null ? DateTime.now() : DateTime.parse(old['date']);
    final time = TextEditingController(text: old?['time']), room = TextEditingController(text: old?['room']);
    final ok = await dialog(context, c['name'], (set) => [
          TextButton.icon(
              icon: const Icon(Icons.event),
              label: Text(dateText(date.toIso8601String())),
              onPressed: () async {
                final d = await pickDate(context, date);
                if (d != null) set(() => date = d);
              }),
          input(time, tr('ساعت امتحان', 'Time')),
          input(room, tr('محل برگزاری', 'Location')),
          if (old != null)
            TextButton.icon(
                icon: const Icon(Icons.delete_outline),
                label: Text(tr('حذف امتحان', 'Delete exam')),
                onPressed: () {
                  change(() => c.remove('exam'));
                  Navigator.pop(context);
                }),
        ]);
    if (ok) change(() => c['exam'] = {'date': date.toIso8601String(), 'time': time.text, 'room': room.text});
  }

  // ---------- یادداشت صوتی ----------
  final recorder = AudioRecorder();
  final player = AudioPlayer();
  final watch = Stopwatch();
  bool recording = false, paused = false;
  String? playing, voiceCourse;
  String voiceId = '';

  Future<void> record(BuildContext context) async {
    try {
      if (!await recorder.hasPermission()) {
        if (context.mounted) say(context, tr('اجازه‌ی میکروفون داده نشد', 'Microphone permission denied'));
        return;
      }
      await player.stop();
      voiceId = 'voice_${DateTime.now().millisecondsSinceEpoch}';
      final path = kIsWeb ? '' : '${(await getApplicationDocumentsDirectory()).path}/$voiceId.m4a';
      await recorder.start(
          const RecordConfig(encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc, bitRate: 32000),
          path: path);
      watch
        ..reset()
        ..start();
      setState(() {
        recording = true;
        paused = false;
        playing = null;
      });
    } catch (e) {
      if (context.mounted) say(context, '$e');
    }
  }

  Future<void> pauseRecord() async {
    paused ? await recorder.resume() : await recorder.pause();
    paused ? watch.start() : watch.stop();
    setState(() => paused = !paused);
  }

  Future<void> stopRecord(BuildContext context) async {
    final url = await recorder.stop();
    watch.stop();
    setState(() => recording = false);
    if (url == null) return;
    try {
      final id = voiceId;
      if (kIsWeb) {
        final bytes = await http.readBytes(Uri.parse(url));
        final p = await SharedPreferences.getInstance();
        await p.setString(id, base64Encode(bytes));
      }
      final fallback = '${tr('ضبط', 'Recording')} ${voices.length + 1}';
      final nameC = TextEditingController(text: fallback);
      if (context.mounted) await dialog(context, tr('عنوان صدا', 'Audio title'), (set) => [input(nameC, tr('عنوان', 'Title'))]);
      change(() => voices.add({
            'id': id,
            if (!kIsWeb) 'path': url,
            'name': nameC.text.trim().isEmpty ? fallback : nameC.text.trim(),
            'course': voiceCourse,
            'sec': watch.elapsed.inSeconds,
            'date': DateTime.now().toIso8601String(),
          }));
    } catch (_) {
      if (context.mounted) say(context, tr('ذخیره نشد. شاید حافظه‌ی مرورگر پر است.', 'Not saved. Browser storage may be full.'));
    }
  }

  Future<void> play(BuildContext context, String id) async {
    await player.stop();
    if (playing == id) {
      setState(() => playing = null);
      return;
    }
    if (kIsWeb) {
      final data = (await SharedPreferences.getInstance()).getString(id);
      if (data != null) await player.play(UrlSource('data:audio/webm;base64,$data'));
      if (data == null) return;
    } else {
      final found = voices.where((v) => v['id'] == id);
      final path = found.isEmpty ? null : found.first['path'] as String?;
      if (path == null || !await File(path).exists()) {
        if (context.mounted) say(context, tr('فایل صدا پیدا نشد', 'Audio not found'));
        return;
      }
      await player.play(DeviceFileSource(path));
    }
    setState(() => playing = id);
  }

  Future<void> removeAudio(Map v) async {
    (await SharedPreferences.getInstance()).remove(v['id']);
    if (!kIsWeb && v['path'] != null) {
      final file = File(v['path']);
      if (await file.exists()) await file.delete();
    }
  }

  List<Widget> voicePage(BuildContext context) => [
        title(pageName(6)),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final c in courses)
            ChoiceChip(
                label: Text(c['name']),
                selected: voiceCourse == c['id'],
                onSelected: (_) => setState(() => voiceCourse = c['id'])),
        ]),
        const SizedBox(height: 12),
        card(
          Column(children: [
            Text(recording ? (paused ? tr('متوقف', 'Paused') : tr('در حال ضبط…', 'Recording…')) : tr('آماده‌ی ضبط', 'Ready')),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton.filled(
                  iconSize: 40,
                  style: IconButton.styleFrom(backgroundColor: pastels[0], foregroundColor: ink),
                  icon: Icon(!recording ? Icons.mic : paused ? Icons.play_arrow : Icons.pause),
                  onPressed: () => recording ? pauseRecord() : record(context)),
              if (recording)
                IconButton(iconSize: 40, icon: const Icon(Icons.stop), onPressed: () => stopRecord(context)),
            ]),
          ]),
          color: teal,
        ),
        for (final v in voices.reversed)
          card(Row(children: [
            IconButton(
                icon: Icon(playing == v['id'] ? Icons.stop_circle : Icons.play_circle), onPressed: () => play(context, v['id'])),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(v['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('${courseName(v['course'])} · ${dateText(v['date'])} · ${clock(v['sec'])}',
                    style: const TextStyle(fontSize: 12)),
              ]),
            ),
            IconButton(
                icon: const Icon(Icons.edit, size: 18),
                onPressed: () async {
                  final name = TextEditingController(text: v['name']);
                  final ok = await dialog(context, tr('تغییر نام', 'Rename'), (set) => [input(name, tr('نام', 'Name'))]);
                  if (ok && name.text.trim().isNotEmpty) change(() => v['name'] = name.text.trim());
                }),
            IconButton(
                icon: const Icon(Icons.delete_outline, size: 18),
                onPressed: () async {
                  if (!await confirm(context, tr('حذف صدا', 'Delete audio'), v['name'], tr('حذف', 'Delete'))) return;
                  await player.stop();
                  await removeAudio(v);
                  change(() => voices.remove(v));
                }),
          ])),
      ];

  // ---------- پشتیبان‌گیری و حذف ----------
  Future<bool> confirm(BuildContext context, String head, String text, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(title: Text(head), content: Text(text), actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('لغو', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
        ]),
      ) ??
      false;

  void say(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> backup(BuildContext context) async {
    await save();
    final p = await SharedPreferences.getInstance();
    await Clipboard.setData(ClipboardData(text: p.getString('studymate')!));
    if (context.mounted) {
      say(context, tr('کپی شد. آن را در Notepad بچسبان و ذخیره کن.', 'Copied. Paste it into a text file and save.'));
    }
  }

  Future<void> restore(BuildContext context) async {
    final text = TextEditingController();
    final ok = await dialog(context, tr('بازیابی پشتیبان', 'Restore backup'), (set) => [
          Text(tr('متن پشتیبان را اینجا بچسبان. اطلاعات فعلی جایگزین می‌شود.',
              'Paste the backup text. Current data will be replaced.')),
          TextField(controller: text, maxLines: 5),
        ]);
    if (!ok) return;
    try {
      final d = jsonDecode(text.text);
      List<Map<String, dynamic>> read(String key) => List<Map<String, dynamic>>.from(d[key] ?? []);
      // اول همه خوانده می‌شود تا با متن خراب چیزی پاک نشود
      if (d['courses'] == null || d['tasks'] == null) throw const FormatException();
      final data = [read('courses'), read('tasks'), read('sessions'), read('notes'), read('terms'), read('voices')];
      if (ticker != null) pauseTimer();
      change(() {
        final lists = [courses, tasks, sessions, notes, terms, voices];
        for (var i = 0; i < lists.length; i++) {
          lists[i]
            ..clear()
            ..addAll(data[i]);
        }
        termName = d['termName'] ?? '';
        seconds = 0;
        openCourse = null;
        noteCourse = null;
        studyCourse = null;
      });
      if (context.mounted) say(context, tr('بازیابی شد', 'Restored'));
    } catch (_) {
      if (context.mounted) say(context, tr('متن پشتیبان درست نیست', 'Invalid backup text'));
    }
  }

  Future<void> clearAll(BuildContext context) async {
    if (!await confirm(context, tr('حذف همه‌ی اطلاعات', 'Clear all data'),
        tr('همه‌ی ترم‌ها، درس‌ها و جزوه‌ها پاک می‌شوند.', 'All terms, courses and notes will be deleted.'),
        tr('ادامه', 'Continue'))) {
      return;
    }
    if (!context.mounted) return;
    if (!await confirm(context, tr('مطمئنی؟', 'Are you sure?'),
        tr('این کار برگشت ندارد.', 'This cannot be undone.'), tr('پاک کن', 'Delete'))) {
      return;
    }
    for (final v in [...voices, for (final t in terms) ...(t['voices'] ?? [])]) {
      await removeAudio(v);
    }
    await player.stop();
    if (ticker != null) pauseTimer();
    change(() {
      for (final list in [courses, tasks, sessions, notes, terms, voices]) {
        list.clear();
      }
      termName = '';
      seconds = 0;
      openCourse = null;
      noteCourse = null;
      studyCourse = null;
    });
  }

  List<Widget> dataTools(BuildContext context) => [
        title(tr('مدیریت اطلاعات', 'Data')),
        card(Row(children: [const Icon(Icons.copy), const SizedBox(width: 10), Text(tr('گرفتن نسخه‌ی پشتیبان', 'Back up'))]),
            onTap: () => backup(context)),
        card(Row(children: [const Icon(Icons.restore), const SizedBox(width: 10), Text(tr('بازیابی پشتیبان', 'Restore'))]),
            onTap: () => restore(context)),
        card(Row(children: [const Icon(Icons.delete_forever), const SizedBox(width: 10), Text(tr('حذف همه‌ی اطلاعات', 'Clear all data'))]),
            color: pastels[0], onTap: () => clearAll(context)),
      ];

  // ---------- ترم‌ها ----------
  String get currentTerm => termName == '' ? tr('ترم فعلی', 'Current term') : termName;

  // ترم فعلی را آرشیو و ترم دیگری را (یا یک ترم خالی) باز می‌کند
  void openTerm(String name, [Map<String, dynamic>? from]) {
    if (ticker != null || seconds > 0) stopTimer();
    change(() {
      terms.add({
        'name': currentTerm,
        'courses': [...courses],
        'tasks': [...tasks],
        'sessions': [...sessions],
        'notes': [...notes],
        'voices': [...voices],
      });
      final data = {'courses': courses, 'tasks': tasks, 'sessions': sessions, 'notes': notes, 'voices': voices};
      data.forEach((key, list) {
        list.clear();
        if (from != null) list.addAll(List<Map<String, dynamic>>.from(from[key] ?? []));
      });
      terms.remove(from);
      termName = name;
      openCourse = null;
      noteCourse = null;
      studyCourse = null;
    });
  }

  Future<String?> askName(BuildContext context, String head, String initial) async {
    final name = TextEditingController(text: initial);
    final ok = await dialog(context, head, (set) => [input(name, tr('نام ترم', 'Term name'))]);
    return ok && name.text.trim().isNotEmpty ? name.text.trim() : null;
  }

  List<Widget> termPage(BuildContext context) => [
        title(pageName(9)),
        card(
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(currentTerm, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                Text(tr('ترم فعال · ${courses.length} درس', 'Active · ${courses.length} courses')),
              ]),
            ),
            IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () async {
                  final n = await askName(context, tr('تغییر نام', 'Rename'), currentTerm);
                  if (n != null) change(() => termName = n);
                }),
          ]),
          color: teal,
        ),
        FilledButton.icon(
            icon: const Icon(Icons.add),
            label: Text(tr('شروع ترم جدید', 'Start new term')),
            onPressed: () async {
              final n = await askName(context, tr('ترم جدید', 'New term'), '');
              if (n != null) openTerm(n);
            }),
        title(tr('آرشیو', 'Archive')),
        if (terms.isEmpty) card(Text(tr('ترم آرشیوشده‌ای نداری', 'No archived terms'))),
        for (final (i, t) in terms.indexed)
          card(
            Row(children: [
              Expanded(
                  child: Text('${t['name']} · ${(t['courses'] as List).length} ${tr('درس', 'courses')}\n${tr('برای باز کردن لمس کن', 'Tap to open')}')),
              IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final ok = await dialog(context, tr('حذف ترم', 'Delete term'), (set) => [
                          Text(tr('همه‌ی اطلاعات «${t['name']}» پاک شود؟ برگشت ندارد. برای حذف «ذخیره» را بزن.',
                              'Delete all data of "${t['name']}"? This cannot be undone. Press Save to delete.')),
                        ]);
                    if (!ok) return;
                    for (final v in (t['voices'] ?? []) as List) {
                      await removeAudio(v);
                    }
                    change(() => terms.remove(t));
                  }),
            ]),
            color: pastels[i % pastels.length],
            onTap: () => openTerm(t['name'], t),
          ),
      ];

  // ---------- آمار و معدل ----------
  Widget progressRow(String label, double value, String text, Color color) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text(label)), Text(text)]),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: value, minHeight: 10, borderRadius: BorderRadius.circular(8), color: color),
        ]),
      );

  List<Widget> statsPage(BuildContext context) {
    final now = DateTime.now();
    final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    final daily = [
      for (final d in days) sessions.where((x) => sameDay(x['date'], d)).fold(0, (a, x) => a + (x['sec'] as int))
    ];
    int ofCourse(Map c) => sessions.where((x) => x['course'] == c['id']).fold(0, (a, x) => a + (x['sec'] as int));
    final total = sessions.fold(0, (a, x) => a + (x['sec'] as int));
    final topDay = daily.fold(1, (a, b) => a > b ? a : b);
    final topCourse = courses.fold(1, (a, c) => a > ofCourse(c) ? a : ofCourse(c));
    final done = tasks.where((t) => t['done'] == true).length;
    final overdue = tasks.where((t) => t['done'] != true && daysLeft(t) < 0).length;
    final graded = courses.where((c) => c['grade'] != null).toList();
    final units = graded.fold(0.0, (a, c) => a + c['units']);
    final gpa = units == 0 ? null : graded.fold(0.0, (a, c) => a + c['grade'] * c['units']) / units;

    return [
      title(pageName(8)),
      card(
        Column(children: [
          Text(tr('معدل ترم', 'Term GPA')),
          Text(gpa == null ? '—' : gpa.toStringAsFixed(2), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold)),
          Text(tr('مجموع مطالعه: ${clock(total)}', 'Total study: ${clock(total)}')),
        ]),
        color: teal,
      ),
      card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('مطالعه‌ی هفت روز اخیر (دقیقه)', 'Last 7 days (minutes)'), style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        SizedBox(
          height: 140,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text('${daily[i] ~/ 60}', style: const TextStyle(fontSize: 11)),
                  Container(
                    width: 20,
                    height: 6 + 90 * daily[i] / topDay,
                    decoration: BoxDecoration(color: pastels[1], borderRadius: BorderRadius.circular(10)),
                  ),
                  Text(dayName(days[i].weekday).substring(0, fa ? 1 : 2), style: const TextStyle(fontSize: 11)),
                ]),
              ),
          ]),
        ),
      ])),
      card(Column(children: [
        progressRow(tr('تکالیف انجام‌شده', 'Completed tasks'), tasks.isEmpty ? 0 : done / tasks.length,
            '${tasks.isEmpty ? 0 : (done * 100 / tasks.length).round()}%', teal),
        Text(tr('عقب‌افتاده: $overdue', 'Overdue: $overdue')),
      ])),
      title(tr('مطالعه‌ی هر درس', 'Study per course')),
      card(Column(children: [
        if (courses.isEmpty) Text(tr('درسی ثبت نشده', 'No courses yet')),
        for (final c in courses) progressRow(c['name'], ofCourse(c) / topCourse, clock(ofCourse(c)), maroon),
      ])),
      title(tr('نمرات (برای ثبت لمس کن)', 'Grades (tap to edit)')),
      for (final c in courses)
        card(
          Row(children: [
            Expanded(child: Text(c['name'])),
            Text(c['grade'] == null ? '—' : tr('${c['grade']} · ${c['units']} واحد', '${c['grade']} · ${c['units']} units')),
          ]),
          color: pastels[c['color']],
          onTap: () => editGrade(context, c),
        ),
    ];
  }

  Future<void> editGrade(BuildContext context, Map<String, dynamic> c) async {
    double? read(String text) {
      var t = text.trim().replaceAll('٫', '.').replaceAll('/', '.');
      for (var i = 0; i < 10; i++) {
        t = t.replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
      }
      return double.tryParse(t);
    }

    final grade = TextEditingController(text: c['grade']?.toString()),
        units = TextEditingController(text: c['units']?.toString() ?? '3');
    final ok = await dialog(context, c['name'], (set) => [
          input(grade, tr('نمره از ۲۰ (خالی = حذف)', 'Grade out of 20 (empty = remove)')),
          input(units, tr('تعداد واحد', 'Units')),
        ]);
    if (!ok) return;
    final g = read(grade.text), u = read(units.text);
    if (grade.text.trim().isEmpty) {
      change(() => c.remove('grade'));
    } else if (g != null && g >= 0 && g <= 20 && u != null && u > 0) {
      change(() {
        c['grade'] = g;
        c['units'] = u;
      });
    }
  }

  // ---------- ساعت کلاس، برنامه‌ی هفتگی، یادآور ----------
  String timeOf(Map c, int day) => c['times']?['$day'] ?? c['time'] ?? '';

  int rank(int d) => jalali ? (d + 1) % 7 : d - 1; // شنبه اول (فارسی) یا دوشنبه اول (انگلیسی)

  List<Map<String, dynamic>> get sortedCourses {
    int key(Map c) {
      final days = (c['days'] as List).cast<int>();
      if (days.isEmpty) return 999999;
      final d = days.reduce((a, b) => rank(a) < rank(b) ? a : b);
      return rank(d) * 10000 + (mins(timeOf(c, d)) ?? 9999);
    }

    return [...courses]..sort((a, b) => key(a).compareTo(key(b)));
  }

  (String, String) dayMonth(String iso) {
    final d = DateTime.parse(iso);
    if (jalali) {
      final f = Jalali.fromDateTime(d).formatter;
      return (f.d, f.mN);
    }
    const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return ('${d.day}', names[d.month - 1]);
  }

  // کارت‌های گرافیکی امتحان‌های پیش رو برای صفحه‌ی خانه
  List<Widget> upcomingExams(BuildContext context) {
    final list = courses.where((c) => c['exam'] != null && daysLeft({'due': c['exam']['date']}) >= 0).toList()
      ..sort((a, b) => (a['exam']['date'] as String).compareTo(b['exam']['date']));
    return [
      title(tr('امتحانات پیش رو', 'Upcoming exams')),
      if (list.isEmpty) card(Text(tr('امتحانی ثبت نشده', 'No exams yet')), color: pastels[1]),
      for (final c in list)
        card(
          Row(children: [
            Container(
              width: 58,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(color: pastels[c['color']], borderRadius: BorderRadius.circular(16)),
              child: Column(children: [
                Text(dayMonth(c['exam']['date']).$1, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: ink)),
                Text(dayMonth(c['exam']['date']).$2, style: const TextStyle(fontSize: 12, color: ink)),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('${c['exam']['time']}  ${c['exam']['room']}'.trim(), style: const TextStyle(fontSize: 12)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: pastels[0], borderRadius: BorderRadius.circular(20)),
              child: Text(countdown(c['exam']['date']), style: const TextStyle(fontSize: 12, color: ink, fontWeight: FontWeight.bold)),
            ),
          ]),
          onTap: () => editExam(context, c),
        ),
    ];
  }

  String dayName(int d) => tr(
      const ['دوشنبه', 'سه‌شنبه', 'چهارشنبه', 'پنج‌شنبه', 'جمعه', 'شنبه', 'یکشنبه'][d - 1],
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d - 1]);

  String endOf(Map c, int day) => c['ends']?['$day'] ?? '';

  String span(Map c, int day) {
    final a = timeOf(c, day), b = endOf(c, day);
    return b == '' ? a : '$a–$b';
  }

  String schedule(Map c) => (c['days'] as List).map((d) => '${dayName(d)} ${span(c, d)}'.trim()).join('، ');

  int? mins(String t) {
    final p = t.split(':');
    if (p.length != 2) return null;
    final h = int.tryParse(p[0].trim()), m = int.tryParse(p[1].trim());
    return h == null || m == null ? null : h * 60 + m;
  }

  String hhmm(int m) => '${(m ~/ 60 % 24).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  String lasting(int m) {
    final hours = m ~/ 60, rest = m % 60;
    return fa
        ? [if (hours > 0) '$hours ساعت', if (rest > 0) '$rest دقیقه'].join(' و ')
        : [if (hours > 0) '${hours}h', if (rest > 0) '${rest}min'].join(' ');
  }

  List<Widget> weekPlan() => [
        for (final d in const [6, 7, 1, 2, 3, 4, 5])
          if (classesOn2(d).isNotEmpty) ...[
            title(dayName(d)),
            for (final c in classesOn2(d))
              card(
                Row(children: [
                  Text(timeOf(c, d) == '' ? '—' : span(c, d), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(width: 16),
                  Expanded(child: Text('${c['name']}  ${c['room']}')),
                ]),
                color: pastels[c['color']],
                onTap: () => setState(() => openCourse = c['id']),
              ),
          ],
      ];

  List<Map<String, dynamic>> classesOn2(int day) =>
      courses.where((c) => (c['days'] as List).contains(day)).toList()
        ..sort((a, b) => timeOf(a, day).compareTo(timeOf(b, day)));

  // تا ۳۰ دقیقه قبل از کلاس، بالای صفحه نمایش داده می‌شود
  List<Widget> reminders(BuildContext context) {
    final now = DateTime.now();
    final out = <Widget>[];
    for (final c in remindClass ? classesOn2(now.weekday) : <Map<String, dynamic>>[]) {
      final p = timeOf(c, now.weekday).split(':');
      if (c['remind'] == false || p.length != 2) continue;
      final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
      if (h == null || m == null) continue;
      final left = h * 60 + m - (now.hour * 60 + now.minute);
      if (left >= 0 && left <= 30) {
        out.add(card(
            Row(children: [
              const Icon(Icons.notifications_active),
              const SizedBox(width: 10),
              Expanded(child: Text(tr('$left دقیقه تا کلاس ${c['name']}', '${c['name']} starts in $left min'))),
            ]),
            color: pastels[4]));
      }
    }
    // تکلیف‌های عقب‌افتاده، امروز و فردا
    final urgent = remindTask ? sortedTasks.where((t) => t['done'] != true && daysLeft(t) <= 1).take(3) : <Map<String, dynamic>>[];
    for (final t in urgent) {
      final n = daysLeft(t);
      final at = (t['time'] ?? '') == '' ? '' : ' ${tr('ساعت', 'at')} ${t['time']}';
      final text = n < 0
          ? tr('«${t['title']}» عقب افتاده', '"${t['title']}" is overdue')
          : n == 0
              ? tr('ددلاین «${t['title']}» امروز$at است', '"${t['title']}" is due today$at')
              : tr('ددلاین «${t['title']}» فردا$at است', '"${t['title']}" is due tomorrow$at');
      out.add(card(
          Row(children: [
            const Icon(Icons.assignment_late_outlined),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ]),
          color: pastels[0],
          onTap: () => editTask(context, t)));
    }
    return out;
  }

  // ---------- صفحه‌ی درس ----------
  List<Widget> courseDetails(BuildContext context, Map<String, dynamic> c) {
    final myTasks = sortedTasks.where((t) => t['course'] == c['id']).toList();
    final myNotes = notes.where((n) => '${n['course']}' == '${c['id']}').toList();
    final total = sessions.where((x) => x['course'] == c['id']).fold(0, (a, x) => a + (x['sec'] as int));
    final exam = c['exam'];
    return [
      Row(children: [
        IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => openCourse = null)),
        const Spacer(),
        FilledButton.icon(
            icon: const Icon(Icons.edit), label: Text(tr('ویرایش', 'Edit')), onPressed: () => editCourse(context, c)),
      ]),
      const SizedBox(height: 10),
      card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(c['name'], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          if (c['prof'] != '') Text('${tr('استاد', 'Professor')}: ${c['prof']}'),
          if (c['room'] != '') Text('${tr('محل', 'Location')}: ${c['room']}'),
          Text(schedule(c)),
          Text('${tr('مجموع مطالعه', 'Studied')}: ${clock(total)}'),
        ]),
        color: pastels[c['color']],
      ),
      title(tr('امتحان', 'Exam')),
      card(
        Row(children: [
          Expanded(
              child: Text(exam == null
                  ? tr('ثبت نشده، برای افزودن لمس کن', 'Not set, tap to add')
                  : '${dateText(exam['date'])} · ${exam['time']} · ${exam['room']} · ${countdown(exam['date'])}')),
          if (exam != null)
            IconButton(
                tooltip: tr('حذف امتحان', 'Delete exam'),
                icon: const Icon(Icons.delete_outline),
                onPressed: () => change(() => c.remove('exam'))),
        ]),
        onTap: () => editExam(context, c),
      ),
      title(tr('تکالیف', 'Assignments')),
      if (myTasks.isEmpty) card(Text(tr('تکلیفی ثبت نشده', 'No assignments'))),
      for (final t in myTasks) taskCard(context, t),
      title('${tr('جزوه‌ها', 'Notes')} (${myNotes.length})'),
      TextButton.icon(
          icon: const Icon(Icons.add),
          label: Text(tr('جزوه‌ی جدید', 'New note')),
          onPressed: () {
            noteCourse = c['id'];
            openNote(context);
            noteCourse = null;
          }),
      for (final n in myNotes)
        card(
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n['title'] == '' ? tr('بدون عنوان', 'Untitled') : n['title'], style: const TextStyle(fontWeight: FontWeight.bold)),
            if (n['body'] != '') Text(n['body'], maxLines: 2, overflow: TextOverflow.ellipsis),
            Text(dateText(n['date']), style: const TextStyle(fontSize: 12)),
          ]),
          onTap: () => openNote(context, n),
        ),
      title(tr('صداهای ضبط‌شده', 'Voice notes')),
      if (!voices.any((v) => v['course'] == c['id'])) card(Text(tr('صدایی ثبت نشده', 'No recordings'))),
      for (final v in voices.reversed.where((v) => v['course'] == c['id']))
        card(
          Row(children: [
            Icon(playing == v['id'] ? Icons.stop_circle : Icons.play_circle),
            const SizedBox(width: 10),
            Expanded(child: Text('${v['name']} · ${dateText(v['date'])} · ${clock(v['sec'])}')),
          ]),
          onTap: () => play(context, v['id']),
        ),
    ];
  }

  // ---------- تقویم ----------
  int monthOffset = 0;
  DateTime picked = DateTime.now();

  bool sameDay(String iso, DateTime d) {
    final x = DateTime.parse(iso);
    return x.year == d.year && x.month == d.month && x.day == d.day;
  }

  List<Map<String, dynamic>> classesOn(DateTime d) => courses.where((c) => (c['days'] as List).contains(d.weekday)).toList();
  List<Map<String, dynamic>> tasksOn(DateTime d) => tasks.where((t) => sameDay(t['due'], d)).toList();
  List<Map<String, dynamic>> examsOn(DateTime d) =>
      courses.where((c) => c['exam'] != null && sameDay(c['exam']['date'], d)).toList();

  // روزهای ماه و عنوان آن (شمسی یا میلادی)
  (String, List<DateTime>) month() {
    final now = DateTime.now();
    if (jalali) {
      final j = Jalali.fromDateTime(now);
      final total = j.year * 12 + j.month - 1 + monthOffset;
      final first = Jalali(total ~/ 12, total % 12 + 1, 1);
      final g = first.toDateTime();
      return (
        '${first.formatter.mN} ${first.year}',
        [for (var i = 0; i < first.monthLength; i++) DateTime(g.year, g.month, g.day + i)]
      );
    }
    final first = DateTime(now.year, now.month + monthOffset);
    const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final length = DateTime(first.year, first.month + 1, 0).day;
    return ('${names[first.month - 1]} ${first.year}', [for (var i = 0; i < length; i++) DateTime(first.year, first.month, i + 1)]);
  }

  bool monthView = true;

  String monthTitle(DateTime d) {
    if (jalali) {
      final j = Jalali.fromDateTime(d);
      return '${j.formatter.mN} ${j.year}';
    }
    const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${names[d.month - 1]} ${d.year}';
  }

  // نقطه‌های رنگی زیر هر روز: کلاس‌ها، امتحان (قرمز) و ددلاین (سبزآبی)
  List<Color> dotsOn(DateTime d) => [
        ...{for (final c in classesOn(d)) strong[c['color']]},
        if (examsOn(d).isNotEmpty) const Color(0xFFE5484D),
        if (tasksOn(d).isNotEmpty) taskColor,
      ].take(4).toList();

  Widget dayCell(DateTime d) {
    final sel = sameDay(picked.toIso8601String(), d), isToday = sameDay(DateTime.now().toIso8601String(), d);
    final dots = dotsOn(d);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => picked = d),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: sel ? teal : null,
            border: isToday && !sel ? Border.all(color: maroon, width: 2) : null,
          ),
          child: Text('${jalali ? Jalali.fromDateTime(d).day : d.day}',
              style: TextStyle(color: sel ? Colors.white : null, fontWeight: sel ? FontWeight.bold : null)),
        ),
        const SizedBox(height: 3),
        SizedBox(
          height: 6,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final c in dots)
              Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          ]),
        ),
      ]),
    );
  }

  List<String> get weekHeads => jalali
      ? (fa ? ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'] : ['Sa', 'Su', 'Mo', 'Tu', 'We', 'Th', 'Fr'])
      : (fa ? ['د', 'س', 'چ', 'پ', 'ج', 'ش', 'ی'] : ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su']);

  Future<DateTime?> pickDate(BuildContext context, DateTime initial) async {
    if (!jalali) {
      return showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2020), lastDate: DateTime(2040));
    }
    var shown = Jalali.fromDateTime(initial);
    final chosen = Jalali.fromDateTime(initial);
    return showDialog<DateTime>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final first = Jalali(shown.year, shown.month, 1);
        final blanks = (first.toDateTime().weekday + 1) % 7;
        return AlertDialog(
          title: Row(children: [
            IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () => set(() => shown = shown.month == 1 ? Jalali(shown.year - 1, 12, 1) : Jalali(shown.year, shown.month - 1, 1))),
            Expanded(child: Text('${shown.formatter.mN} ${shown.year}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16))),
            IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () => set(() => shown = shown.month == 12 ? Jalali(shown.year + 1, 1, 1) : Jalali(shown.year, shown.month + 1, 1))),
          ]),
          content: SizedBox(
            width: 320,
            child: GridView.count(crossAxisCount: 7, shrinkWrap: true, children: [
              for (final h in weekHeads) Center(child: Text(h, style: const TextStyle(fontSize: 12))),
              for (var i = 0; i < blanks; i++) const SizedBox(),
              for (var day = 1; day <= first.monthLength; day++)
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.pop(ctx, Jalali(shown.year, shown.month, day).toDateTime()),
                  child: Container(
                    margin: const EdgeInsets.all(3),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: chosen.year == shown.year && chosen.month == shown.month && chosen.day == day ? teal : null),
                    child: Text('$day',
                        style: TextStyle(color: chosen.year == shown.year && chosen.month == shown.month && chosen.day == day ? Colors.white : null)),
                  ),
                ),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('لغو', 'Cancel')))],
        );
      }),
    );
  }

  Widget calendarCard() {
    final heads = weekHeads;
    late final String name;
    late final Widget body;
    if (monthView) {
      final (n, days) = month();
      name = n;
      final blanks = jalali ? (days.first.weekday + 1) % 7 : days.first.weekday - 1;
      body = GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 0.85,
        children: [
          for (final h in heads) Center(child: Text(h, style: const TextStyle(fontSize: 12))),
          for (var i = 0; i < blanks; i++) const SizedBox(),
          for (final d in days) dayCell(d),
        ],
      );
    } else {
      final start = picked.subtract(Duration(days: jalali ? (picked.weekday + 1) % 7 : picked.weekday - 1));
      final week = [for (var i = 0; i < 7; i++) DateTime(start.year, start.month, start.day + i)];
      name = monthTitle(picked);
      body = Row(children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Column(children: [
              Text(heads[i], style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 6),
              dayCell(week[i]),
            ]),
          ),
      ]);
    }
    return card(Column(children: [
      Row(children: [
        ChoiceChip(
            label: Text(tr('ماهانه', 'Month')), selected: monthView, onSelected: (_) => setState(() => monthView = true)),
        const SizedBox(width: 6),
        ChoiceChip(
            label: Text(tr('هفتگی', 'Week')), selected: !monthView, onSelected: (_) => setState(() => monthView = false)),
        const Spacer(),
        IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() => monthView ? monthOffset-- : picked = picked.subtract(const Duration(days: 7)))),
        Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
        IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () => setState(() => monthView ? monthOffset++ : picked = picked.add(const Duration(days: 7)))),
      ]),
      body,
    ]));
  }

  List<Ev> dayEvents(BuildContext context, DateTime d) {
    final out = <Ev>[];
    for (final c in classesOn(d)) {
      final a = mins(timeOf(c, d.weekday)), b = mins(endOf(c, d.weekday));
      out.add(Ev(
          a,
          b,
          Icons.menu_book,
          c['name'],
          [
            if (a != null) span(c, d.weekday),
            if (a != null && b != null && b > a) lasting(b - a),
            if ((c['room'] ?? '') != '') c['room'],
          ].join(' · '),
          strong[c['color']],
          () => setState(() {
                tab = 1;
                openCourse = c['id'];
              })));
    }
    for (final c in examsOn(d)) {
      final x = c['exam'];
      out.add(Ev(
          mins('${x['time']}'),
          null,
          Icons.school,
          '${tr('امتحان', 'Exam')} ${c['name']}',
          [x['time'], x['room']].where((v) => v != null && '$v' != '').join(' · '),
          const Color(0xFFE5484D),
          () => editExam(context, c)));
    }
    for (final t in tasksOn(d)) {
      out.add(Ev(mins('${t['time'] ?? ''}'), null, t['done'] == true ? Icons.check : Icons.assignment,
          '${tr('ددلاین', 'Due')}: ${t['title']}', courseName(t['course']), taskColor, () => editTask(context, t)));
    }
    for (final x in sessions.where((x) => sameDay(x['date'], d))) {
      final at = DateTime.parse(x['date']);
      final end = at.hour * 60 + at.minute, start = end - (x['sec'] as int) ~/ 60;
      out.add(Ev(start < 0 ? 0 : start, end, Icons.timer, '${tr('مطالعه', 'Study')}: ${courseName(x['course'])}',
          clock(x['sec']), const Color(0xFF7357D9), null));
    }
    out.sort((a, b) {
      if (a.start == null && b.start == null) return 0;
      if (a.start == null) return 1;
      if (b.start == null) return -1;
      return a.start!.compareTo(b.start!);
    });
    return out;
  }

  Widget timelineRow(Ev e, bool last) {
    final len = e.start != null && e.end != null ? e.end! - e.start! : 0;
    final h = (50 + (len - 45).clamp(0, 120) * 0.45).toDouble();
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
          width: 48,
          child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(e.start == null ? '' : hhmm(e.start!), style: const TextStyle(fontSize: 12)))),
      Column(children: [
        GestureDetector(
          onTap: e.onTap,
          child: Container(
            width: 46,
            height: h,
            decoration: BoxDecoration(color: e.color, borderRadius: BorderRadius.circular(23)),
            child: Icon(e.icon, color: Colors.white),
          ),
        ),
        if (!last) Container(width: 2, height: 16, color: Colors.grey.withAlpha(90)),
      ]),
      const SizedBox(width: 12),
      Expanded(
        child: GestureDetector(
          onTap: e.onTap,
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              if (e.sub != '') Text(e.sub, style: const TextStyle(fontSize: 12)),
            ]),
          ),
        ),
      ),
    ]);
  }

  List<Widget> timeline(BuildContext context) {
    final list = dayEvents(context, picked);
    return [
      title('${dayName(picked.weekday)} ${dateText(picked.toIso8601String())}'),
      if (list.isEmpty) card(Text(tr('برنامه‌ای برای این روز نیست', 'Nothing on this day')), color: pastels[3]),
      for (final (i, e) in list.indexed) timelineRow(e, i == list.length - 1),
      const SizedBox(height: 12),
    ];
  }

  List<Widget> calendar(BuildContext context) => [title(pageName(4)), calendarCard(), ...timeline(context)];

  // ---------- جزوه‌ها ----------
  String query = '';
  String? noteCourse;

  List<Widget> noteList(BuildContext context) {
    bool match(Map n) =>
        (noteCourse == null || n['course'] == noteCourse) &&
        '${n['title']} ${n['body']} ${(n['checks'] as List).map((c) => c['text']).join(' ')}'
            .toLowerCase()
            .contains(query.toLowerCase());
    final list = notes.where(match).toList()
      ..sort((a, b) {
        if (a['pin'] != b['pin']) return a['pin'] ? -1 : 1;
        return (b['date'] as String).compareTo(a['date']);
      });
    return [
      title(pageName(5)),
      TextFormField(
          initialValue: query,
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr('جست‌وجو', 'Search')),
          onChanged: (v) => setState(() => query = v)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 4, children: [
        ChoiceChip(
            label: Text(tr('همه', 'All')), selected: noteCourse == null, onSelected: (_) => setState(() => noteCourse = null)),
        for (final c in courses)
          ChoiceChip(
              label: Text(c['name']),
              selected: noteCourse == c['id'],
              onSelected: (_) => setState(() => noteCourse = c['id'])),
      ]),
      const SizedBox(height: 12),
      if (list.isEmpty) card(Text(tr('جزوه‌ای پیدا نشد. با + بساز', 'No notes. Tap + to write one'))),
      for (final n in list)
        card(
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(n['title'] == '' ? tr('بدون عنوان', 'Untitled') : n['title'],
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                if (n['body'] != '') Text(n['body'], maxLines: 2, overflow: TextOverflow.ellipsis),
                Text('${courseName(n['course'])} · ${dateText(n['date'])}', style: const TextStyle(fontSize: 12)),
              ]),
            ),
            IconButton(
                icon: Icon(n['pin'] ? Icons.push_pin : Icons.push_pin_outlined),
                onPressed: () => change(() => n['pin'] = !n['pin'])),
            IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => change(() => notes.remove(n))),
          ]),
          onTap: () => openNote(context, n),
        ),
    ];
  }

  Future<void> openNote(BuildContext context, [Map<String, dynamic>? old]) async {
    final note = old ??
        <String, dynamic>{
          'title': '',
          'body': '',
          'course': noteCourse,
          'date': DateTime.now().toIso8601String(),
          'pin': false,
          'checks': [],
        };
    await Navigator.push(context, MaterialPageRoute(builder: (_) => NoteEditor(note)));
    setState(() {});
  }

  // ---------- تایمر مطالعه ----------
  Timer? ticker;
  int seconds = 0; // زمان سپری‌شده‌ی بازه‌ی فعلی
  int before = 0;
  DateTime? startedAt;
  bool pomodoro = false, onBreak = false;
  String? studyCourse;

  int get limit => (onBreak ? 5 : 25) * 60;

  @override
  void dispose() {
    ticker?.cancel();
    recorder.dispose();
    player.dispose();
    minute?.cancel();
    super.dispose();
  }

  void startTimer() {
    startedAt = DateTime.now();
    before = seconds;
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => seconds = before + DateTime.now().difference(startedAt!).inSeconds);
      if (pomodoro && seconds >= limit) {
        pauseTimer();
        if (!onBreak) logSession(limit);
        setState(() {
          onBreak = !onBreak;
          seconds = 0;
        });
      }
    });
    setState(() {});
  }

  void pauseTimer() {
    ticker?.cancel();
    setState(() => ticker = null);
  }

  void logSession(int sec) =>
      change(() => sessions.add({'course': studyCourse, 'sec': sec, 'date': DateTime.now().toIso8601String()}));

  void stopTimer() {
    pauseTimer();
    if (!onBreak && seconds > 0) logSession(seconds);
    setState(() {
      seconds = 0;
      onBreak = false;
    });
  }

  String clock(int s) =>
      '${s >= 3600 ? '${s ~/ 3600}:' : ''}${(s ~/ 60 % 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  int studied(int days) => sessions
      .where((x) => -daysLeft({'due': x['date']}) < days)
      .fold(0, (a, x) => a + (x['sec'] as int));

  List<Widget> timerPage() {
    final running = ticker != null;
    return [
      title(pageName(7)),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final c in courses)
          ChoiceChip(
              label: Text(c['name']),
              selected: studyCourse == c['id'],
              onSelected: running || seconds > 0 ? null : (_) => setState(() => studyCourse = c['id'])),
      ]),
      SwitchListTile(
          title: Text(tr('پومودورو (۲۵ + ۵ دقیقه)', 'Pomodoro (25 + 5 min)')),
          value: pomodoro,
          onChanged: running || seconds > 0
              ? null
              : (v) => setState(() {
                    pomodoro = v;
                    onBreak = false;
                  })),
      card(
        Column(children: [
          Text(onBreak ? tr('استراحت', 'Break') : tr('مطالعه', 'Focus')),
          const SizedBox(height: 16),
          SizedBox(
            width: 200,
            height: 200,
            child: Stack(fit: StackFit.expand, children: [
              CircularProgressIndicator(
                  value: pomodoro ? seconds / limit : (seconds % 60) / 60,
                  strokeWidth: 12,
                  color: pastels[0],
                  backgroundColor: Colors.white24),
              Center(
                child: Text(clock(pomodoro ? limit - seconds : seconds),
                    style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold)),
              ),
            ]),
          ),
          const SizedBox(height: 18),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: pastels[0], foregroundColor: ink),
                onPressed: running ? pauseTimer : startTimer,
                icon: Icon(running ? Icons.pause : Icons.play_arrow, color: ink),
                label: Text(running ? tr('توقف', 'Pause') : seconds > 0 ? tr('ادامه', 'Resume') : tr('شروع', 'Start'))),
            IconButton(tooltip: tr('پایان و ذخیره', 'Stop & save'), icon: const Icon(Icons.stop), onPressed: stopTimer),
            IconButton(
                tooltip: tr('از نو', 'Reset'),
                icon: const Icon(Icons.refresh),
                onPressed: () {
                  pauseTimer();
                  setState(() => seconds = 0);
                }),
          ]),
        ]),
        color: teal,
      ),
      card(Text(tr('امروز: ${clock(studied(1))}     هفت روز اخیر: ${clock(studied(7))}',
          'Today: ${clock(studied(1))}     Last 7 days: ${clock(studied(7))}'))),
      title(tr('تاریخچه', 'History')),
      for (final x in sessions.reversed.take(20))
        card(Row(children: [
          Expanded(child: Text('${courseName(x['course'])} · ${dateText(x['date'])}')),
          Text(clock(x['sec'])),
          IconButton(icon: const Icon(Icons.close, size: 16), onPressed: () => change(() => sessions.remove(x))),
        ])),
    ];
  }

}

class NoteEditor extends StatefulWidget {
  const NoteEditor(this.note, {super.key});
  final Map<String, dynamic> note;
  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  Map<String, dynamic> get n => widget.note;

  // ذخیره‌ی خودکار بعد از هر تغییر
  void auto(VoidCallback f) {
    setState(f);
    if (!notes.contains(n)) notes.add(n);
    save();
  }

  TextDirection dir(String s) {
    if (s.isEmpty) return fa ? TextDirection.rtl : TextDirection.ltr;
    return RegExp(r'^[^A-Za-z]*[\u0600-\u06FF]').hasMatch(s) ? TextDirection.rtl : TextDirection.ltr;
  }

  Widget field(Map m, String key, String hint, {int? lines = 1, TextStyle? style}) => TextFormField(
        key: ValueKey('${identityHashCode(m)}$key'),
        initialValue: m[key],
        maxLines: lines,
        style: style,
        textDirection: dir(m[key]),
        decoration: InputDecoration(hintText: hint, border: InputBorder.none),
        onChanged: (v) => auto(() => m[key] = v),
      );

  Widget toggle(String key, IconData icon, String tip) => IconButton(
      tooltip: tip,
      isSelected: n[key] == true,
      style: IconButton.styleFrom(backgroundColor: n[key] == true ? pastels[1] : null, foregroundColor: n[key] == true ? ink : null),
      icon: Icon(icon),
      onPressed: () => auto(() => n[key] = n[key] != true));

  void resize(int step) => auto(() => n['size'] = ((n['size'] ?? 16) + step).clamp(12, 32));

  // تنظیمات ظاهری روی کل متن همین جزوه اعمال می‌شود
  Widget toolbar() => Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
        toggle('bold', Icons.format_bold, tr('ضخیم', 'Bold')),
        toggle('italic', Icons.format_italic, tr('مورب', 'Italic')),
        toggle('under', Icons.format_underlined, tr('زیرخط', 'Underline')),
        toggle('strike', Icons.format_strikethrough, tr('خط‌خورده', 'Strikethrough')),
        toggle('mark', Icons.border_color, tr('هایلایت', 'Highlight')),
        IconButton(tooltip: tr('کوچک‌تر', 'Smaller'), icon: const Icon(Icons.text_decrease), onPressed: () => resize(-2)),
        IconButton(tooltip: tr('بزرگ‌تر', 'Larger'), icon: const Icon(Icons.text_increase), onPressed: () => resize(2)),
        for (final color in const <int?>[null, 0xFF4F7396, 0xFF8A3B3B, 0xFF2F6FA8, 0xFFB7791F])
          InkWell(
              onTap: () => auto(() => n['ink'] = color),
              child: CircleAvatar(
                  radius: 12,
                  backgroundColor: color == null ? Colors.grey : Color(color),
                  child: n['ink'] == color ? const Icon(Icons.check, size: 14, color: Colors.white) : null)),
      ]);

  @override
  Widget build(BuildContext context) {
    final checks = n['checks'] as List;
    return Scaffold(
      appBar: AppBar(title: Text(tr('ذخیره‌ی خودکار', 'Auto saved'), style: const TextStyle(fontSize: 14))),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        field(n, 'title', tr('عنوان', 'Title'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
              courses.isEmpty
                  ? tr('هنوز درسی در این ترم نداری. اول از صفحه‌ی «درس‌ها» اضافه کن.', 'No courses in this term yet. Add one first.')
                  : tr('این جزوه برای کدام درس است؟', 'Which course is this note for?'),
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final c in courses)
            ChoiceChip(
                label: Text(c['name']), selected: n['course'] == c['id'], onSelected: (_) => auto(() => n['course'] = c['id'])),
        ]),
        toolbar(),
        field(n, 'body', tr('جزوه‌ات را بنویس…', 'Write your note…'),
            lines: null,
            style: TextStyle(
              fontSize: (n['size'] ?? 16).toDouble(),
              fontWeight: n['bold'] == true ? FontWeight.bold : FontWeight.normal,
              fontStyle: n['italic'] == true ? FontStyle.italic : FontStyle.normal,
              decoration: TextDecoration.combine([
                if (n['under'] == true) TextDecoration.underline,
                if (n['strike'] == true) TextDecoration.lineThrough,
              ]),
              color: n['ink'] == null ? null : Color(n['ink']),
              backgroundColor: n['mark'] == true ? const Color(0x88F4F6A8) : null,
            )),
        const Divider(),
        for (final c in checks)
          Row(key: ObjectKey(c), children: [
            Checkbox(value: c['done'], onChanged: (v) => auto(() => c['done'] = v)),
            Expanded(
                child: field(c, 'text', tr('مورد', 'Item'),
                    style: TextStyle(decoration: c['done'] ? TextDecoration.lineThrough : null))),
            IconButton(icon: const Icon(Icons.close, size: 16), onPressed: () => auto(() => checks.remove(c))),
          ]),
        TextButton.icon(
            icon: const Icon(Icons.add),
            label: Text(tr('مورد چک‌لیست', 'Checklist item')),
            onPressed: () => auto(() => checks.add({'text': '', 'done': false}))),
      ]),
    );
  }
}
