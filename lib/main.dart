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

const teal = Color(0xFF0A4D5E);
const pastels = [Color(0xFFF2CDEA), Color(0xFFD3CEF5), Color(0xFFC9E7F1), Color(0xFFD5F1CC), Color(0xFFF4F6A8)];
const ink = Color(0xFF17272C);

// ذخیره‌ی محلی (در مرحله‌ی ۲ با دیتابیس جایگزین می‌شود)
bool fa = true, dark = false, remindClass = true, remindTask = true;
List<Map<String, dynamic>> courses = [], tasks = [], sessions = [], notes = [];
List<Map<String, dynamic>> terms = []; // ترم‌های آرشیوشده
String termName = '';
List<Map<String, dynamic>> voices = []; // مشخصات صداها؛ خود صدا جدا ذخیره می‌شود
String tr(String f, String e) => fa ? f : e;

Future<void> save() async {
  final p = await SharedPreferences.getInstance();
  await p.setString('studymate', jsonEncode({'fa': fa, 'dark': dark, 'remindClass': remindClass, 'remindTask': remindTask, 'courses': courses, 'tasks': tasks, 'sessions': sessions, 'notes': notes, 'terms': terms, 'termName': termName, 'voices': voices}));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final raw = (await SharedPreferences.getInstance()).getString('studymate');
  if (raw != null) {
    final d = jsonDecode(raw);
    fa = d['fa'];
    dark = d['dark'];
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
        colorScheme: ColorScheme.fromSeed(seedColor: teal, brightness: dark ? Brightness.dark : Brightness.light),
        scaffoldBackgroundColor: dark ? const Color(0xFF101A1D) : const Color(0xFFEAF2F4),
      ),
      builder: (_, child) => Directionality(textDirection: fa ? TextDirection.rtl : TextDirection.ltr, child: child!),
      home: Builder(builder: (context) {
        if (splash) {
          return const Scaffold(
            backgroundColor: teal,
            body: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.auto_stories, size: 72, color: Color(0xFFF2CDEA)),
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
        card(SwitchListTile(title: const Text('English'), value: !fa, onChanged: (v) => change(() => fa = !v))),
        ...dataTools(context),
        card(Text(tr('StudyMate، برنامه‌ریز تحصیلی آفلاین', 'StudyMate, an offline study planner')), color: pastels[1]),
      ];
    }
    if (tab == 11) {
      return [
        title(tr('بیشتر', 'More')),
        GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisSpacing: 12, childAspectRatio: 1.5, children: [
          for (var i = 0; i < pages.length; i++)
            if (!bar.contains(i))
            card(
              Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(pages[i].$3, size: 30),
                  const SizedBox(height: 6),
                  Text(pageName(i)),
                ]),
              ),
              color: pastels[i % pastels.length],
              onTap: () => setState(() => tab = i),
            ),
        ]),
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
              Text(tr('این صفحه در مرحله‌ی بعد ساخته می‌شود 🌸', 'Coming in a later phase 🌸')),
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
    final c = color ?? (dark ? const Color(0xFF1C2A2F) : Colors.white);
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
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Text(s, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)));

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
    if (!fa) return '${d.year}/${d.month}/${d.day}';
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
            if (!done && t['doing'] == true) Text(tr('⏳ در حال انجام', '⏳ In progress'), style: const TextStyle(fontSize: 12)),
            if ((t['desc'] ?? '') != '')
              Text(t['desc'], maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
            if (((t['checks'] ?? []) as List).isNotEmpty)
              Text('☑ ${(t['checks'] as List).where((c) => c['done'] == true).length}/${(t['checks'] as List).length}',
                  style: const TextStyle(fontSize: 12)),
          ]),
        ),
        if (t['high'] == true) const Icon(Icons.flag, color: Colors.pinkAccent),
        IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => change(() => tasks.remove(t))),
      ]),
      onTap: () => editTask(context, t),
    );
  }

  List<Widget> home(BuildContext context) {
    final open = sortedTasks.where((t) => t['done'] != true).toList();
    final today = courses.where((c) => (c['days'] as List).contains(DateTime.now().weekday)).toList();
    return [
      Row(children: [
        Expanded(
            child: Text(tr('سلام 👋\nامروز چی بخونیم؟', 'Hello 👋\nReady to study?'),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
        TextButton(onPressed: () => change(() => fa = !fa), child: Text(fa ? 'EN' : 'فا')),
        IconButton(
            icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: () => change(() => dark = !dark)),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        big(tr('درس جدید', 'New course'), Icons.auto_stories_outlined, pastels[0], () => editCourse(context)),
        const SizedBox(width: 12),
        big(tr('تکلیف جدید', 'New task'), Icons.edit_note, teal, () => editTask(context)),
      ]),
      card(Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        for (final s in [
          (open.length, tr('انجام‌نشده', 'Open')),
          (open.where((t) => daysLeft(t) < 0).length, tr('عقب‌افتاده', 'Overdue')),
          (courses.length, tr('درس', 'Courses')),
        ])
          Column(children: [
            Text('${s.$1}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
            Text(s.$2, style: const TextStyle(fontSize: 12)),
          ]),
      ])),
      weekStrip(),
      title(tr('کلاس‌های امروز', "Today's classes")),
      if (today.isEmpty) card(Text(tr('امروز کلاسی نداری 🌿', 'No classes today 🌿')), color: pastels[3]),
      for (final c in today) courseCard(context, c),
      title(tr('ددلاین‌های نزدیک', 'Upcoming deadlines')),
      if (open.isEmpty) card(Text(tr('تکلیف انجام‌نشده‌ای نداری ✨', 'Nothing due ✨')), color: pastels[1]),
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
        if (weekly) ...weekPlan() else for (final c in courses) courseCard(context, c),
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
              TextButton.icon(
                  icon: const Icon(Icons.schedule),
                  label: Text('${names[i]}: ${(times['${week[i]}'] ?? '') == '' ? tr('انتخاب ساعت', 'Pick time') : times['${week[i]}']}'),
                  onPressed: () async {
                    final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 8, minute: 0));
                    if (t != null) {
                      set(() => times['${week[i]}'] =
                          '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                    }
                  }),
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
      c.addAll({'name': name.text.trim(), 'prof': prof.text, 'times': times, 'remind': remind, 'room': room.text, 'days': days.toList(), 'color': color});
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
                  final d = await showDatePicker(
                      context: context, initialDate: due, firstDate: DateTime(2020), lastDate: DateTime(2040));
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
                final d = await showDatePicker(
                    context: context, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2040));
                if (d != null) set(() => date = d);
              }),
          input(time, tr('ساعت امتحان', 'Time')),
          input(room, tr('محل برگزاری', 'Location')),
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
      change(() => voices.add({
            'id': id,
            if (!kIsWeb) 'path': url,
            'name': '${tr('ضبط', 'Recording')} ${voices.length + 1}',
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
        for (final c in courses) progressRow(c['name'], ofCourse(c) / topCourse, clock(ofCourse(c)), Colors.pinkAccent),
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

  String dayName(int d) => tr(
      const ['دوشنبه', 'سه‌شنبه', 'چهارشنبه', 'پنج‌شنبه', 'جمعه', 'شنبه', 'یکشنبه'][d - 1],
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d - 1]);

  String schedule(Map c) => (c['days'] as List).map((d) => '${dayName(d)} ${timeOf(c, d)}'.trim()).join('، ');

  List<Widget> weekPlan() => [
        for (final d in const [6, 7, 1, 2, 3, 4, 5])
          if (classesOn2(d).isNotEmpty) ...[
            title(dayName(d)),
            for (final c in classesOn2(d))
              card(
                Row(children: [
                  Text(timeOf(c, d) == '' ? '—' : timeOf(c, d), style: const TextStyle(fontWeight: FontWeight.bold)),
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
    final myNotes = notes.where((n) => n['course'] == c['id']).toList();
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
        Text(exam == null
            ? tr('ثبت نشده، برای افزودن لمس کن', 'Not set, tap to add')
            : '${dateText(exam['date'])} · ${exam['time']} · ${exam['room']} · ${countdown(exam['date'])}'),
        onTap: () => editExam(context, c),
      ),
      title(tr('تکالیف', 'Assignments')),
      if (myTasks.isEmpty) card(Text(tr('تکلیفی ثبت نشده', 'No assignments'))),
      for (final t in myTasks) taskCard(context, t),
      title(tr('جزوه‌ها', 'Notes')),
      TextButton.icon(
          icon: const Icon(Icons.add),
          label: Text(tr('جزوه‌ی جدید', 'New note')),
          onPressed: () {
            noteCourse = c['id'];
            openNote(context);
            noteCourse = null;
          }),
      for (final n in myNotes)
        card(Text(n['title'] == '' ? tr('بدون عنوان', 'Untitled') : n['title']), onTap: () => openNote(context, n)),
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
    if (fa) {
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

  List<Widget> calendar(BuildContext context) {
    final (name, days) = month();
    final blanks = fa ? (days.first.weekday + 1) % 7 : days.first.weekday - 1;
    final heads = fa ? ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'] : ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
    final today = DateTime.now();
    final events = [
      for (final c in examsOn(picked)) (Icons.school, '${tr('امتحان', 'Exam')}: ${c['name']} ${c['exam']['time']}', 0),
      for (final t in tasksOn(picked)) (Icons.task_alt, '${tr('ددلاین', 'Due')}: ${t['title']}', 1),
      for (final c in classesOn(picked)) (Icons.menu_book, '${tr('کلاس', 'Class')}: ${c['name']} ${timeOf(c, picked.weekday)}', c['color'] as int),
      for (final x in sessions.where((x) => sameDay(x['date'], picked)))
        (Icons.timer, '${tr('مطالعه', 'Study')}: ${courseName(x['course'])} ${clock(x['sec'])}', 3),
    ];
    return [
      title(pageName(4)),
      card(Column(children: [
        Row(children: [
          IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => monthOffset--)),
          Expanded(child: Text(name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold))),
          IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => setState(() => monthOffset++)),
        ]),
        GridView.count(crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), children: [
          for (final h in heads) Center(child: Text(h, style: const TextStyle(fontSize: 12))),
          for (var i = 0; i < blanks; i++) const SizedBox(),
          for (final d in days)
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => setState(() => picked = d),
              child: Container(
                margin: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: sameDay(picked.toIso8601String(), d) ? teal : null,
                  border: sameDay(today.toIso8601String(), d) ? Border.all(color: Colors.pinkAccent, width: 2) : null,
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('${fa ? Jalali.fromDateTime(d).day : d.day}',
                      style: TextStyle(color: sameDay(picked.toIso8601String(), d) ? Colors.white : null)),
                  // نقطه: امتحان یا ددلاین
                  if (examsOn(d).isNotEmpty || tasksOn(d).isNotEmpty)
                    const CircleAvatar(radius: 3, backgroundColor: Colors.pinkAccent),
                ]),
              ),
            ),
        ]),
      ])),
      title(dateText(picked.toIso8601String())),
      if (events.isEmpty) card(Text(tr('برنامه‌ای برای این روز نیست 🌿', 'Nothing on this day 🌿'))),
      for (final e in events)
        card(Row(children: [Icon(e.$1), const SizedBox(width: 10), Expanded(child: Text(e.$2))]), color: pastels[e.$3]),
    ];
  }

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
          Text(onBreak ? tr('استراحت ☕', 'Break ☕') : tr('مطالعه 📚', 'Focus 📚')),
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
        for (final color in const <int?>[null, 0xFF0A8F8F, 0xFFD6459B, 0xFF7357D9, 0xFFE07A1F])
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
