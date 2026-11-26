import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

const Color lightBackground = Color(0xFFFEFAF4);
const Color lightPrimary = Color(0xFF397A9B);
const Color lightText = Color(0xFF243B53);

const Color darkBackground = Color(0xFF14212B);
const Color darkCards = Color(0xFF203247);
const Color darkPrimary = Color(0xFF397A9B);
const Color darkAccent = Color(0xFFA0D6E8);

const Color completedColor = Color(0xFF2EAD62);

final FlutterLocalNotificationsPlugin notifications =
    FlutterLocalNotificationsPlugin();

const String tasksStorageKey = 'mahamy_saved_tasks';
const String moodsStorageKey = 'mahamy_daily_moods';
const String monthlyEventsKey = 'mahamy_monthly_events';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeNotifications();
  runApp(const MahamyApp());
}

// ==================== الإشعارات ====================

Future<void> initializeNotifications() async {
  try {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const settings = InitializationSettings(
      android: androidSettings,
    );

    await notifications.initialize(settings);

    final androidPlugin = notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    await androidPlugin?.requestNotificationsPermission();
    await scheduleAllNotifications();
  } catch (e) {
    debugPrint('Notification initialization error: $e');
  }
}

Future<void> scheduleAllNotifications() async {
  try {
    await notifications.cancelAll();

    final reminders = [
      {'title': 'صحصح', 'body': 'يلا ابدأ يومك، عندك حاجات تعملها'},
      {'title': 'اهدى كده', 'body': 'خد نفس وروق شوية'},
      {'title': 'طبطب على نفسك', 'body': 'عملت اللي عليك، كمل'},
      {'title': 'عاش يا بطل', 'body': 'مكمل وبتعمل اللي عليك'},
      {'title': 'اشرب مية', 'body': 'قوم اشرب مية وريح دقيقتين'},
      {'title': 'فكها شوية', 'body': 'اضحك، اليوم هيعدي'},
      {'title': 'الحمد لله', 'body': 'الحمد لله على كل حاجة'},
      {'title': 'بص على يومك', 'body': 'شوف عملت ايه النهاردة'},
      {'title': 'نام بدري', 'body': 'سامح نفسك ونام مرتاح'},
    ];

    const remindHours = [7, 9, 11, 13, 15, 17, 19, 21, 22];
    final now = tz.TZDateTime.now(tz.local);

    for (int i = 0; i < reminders.length; i++) {
      final hour = remindHours[i];

      var scheduledTime = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
      );

      if (!scheduledTime.isAfter(now)) {
        scheduledTime = scheduledTime.add(
          const Duration(days: 1),
        );
      }

      await notifications.zonedSchedule(
        100 + i,
        reminders[i]['title'],
        reminders[i]['body'],
        scheduledTime,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'daily_reminders',
            'تذكيرات يومية',
            channelDescription: 'تذكيرات تطبيق مهامي اليومية',
            importance: Importance.max,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode:
            AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  } catch (e) {
    debugPrint('Scheduling error: $e');
  }
}

// ==================== التطبيق ====================

class MahamyApp extends StatefulWidget {
  const MahamyApp({super.key});

  @override
  State<MahamyApp> createState() => _MahamyAppState();
}

class _MahamyAppState extends State<MahamyApp> {
  bool isDark = false;

  void changeTheme() {
    setState(() {
      isDark = !isDark;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'مهامي',
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: lightBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: lightPrimary,
          brightness: Brightness.light,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: lightBackground,
          foregroundColor: lightText,
          centerTitle: true,
        ),
        cardTheme: const CardThemeData(
          color: Colors.white,
          elevation: 1,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: darkBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: darkPrimary,
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: darkBackground,
          foregroundColor: darkAccent,
          centerTitle: true,
        ),
        cardTheme: const CardThemeData(
          color: darkCards,
          elevation: 1,
        ),
      ),
      home: HomePage(
        isDark: isDark,
        onThemeChanged: changeTheme,
      ),
    );
  }
}

// ==================== الصفحة الرئيسية ====================

class HomePage extends StatefulWidget {
  final bool isDark;
  final VoidCallback onThemeChanged;

  const HomePage({
    super.key,
    required this.isDark,
    required this.onThemeChanged,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int selectedIndex = 0;

  List<String> myTasks = [];
  List<bool> isFinished = [];
  List<String> taskFeelings = [];
  List<String> feelingDates = [];

  Map<String, String> dailyMoods = {};

  // سجل الأحداث الذي تُبنى منه المقارنة الشهرية.
  List<Map<String, String>> monthlyEvents = [];

  final TextEditingController myController = TextEditingController();

  final List<String> pageTitles = [
    'مهامي',
    'أنا ومهامي',
    'ذكرياتي',
    'الإعدادات',
  ];

  @override
  void initState() {
    super.initState();
    loadTasks();
    loadMoods();
    loadMonthlyEvents();
  }

  String get todayKey {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  String monthKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}';
  }

  // ==================== سجل الأحداث الشهري ====================

  Future<void> loadMonthlyEvents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(monthlyEventsKey);

      if (saved == null) return;

      final decoded = jsonDecode(saved);
      if (decoded is! List) return;

      final result = <Map<String, String>>[];

      for (final item in decoded) {
        if (item is Map) {
          result.add({
            'type': item['type']?.toString() ?? '',
            'date': item['date']?.toString() ?? '',
            'value': item['value']?.toString() ?? '',
          });
        }
      }

      if (!mounted) return;

      setState(() {
        monthlyEvents = result;
      });
    } catch (e) {
      debugPrint('Loading monthly events error: $e');
    }
  }

  Future<void> saveMonthlyEvents() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        monthlyEventsKey,
        jsonEncode(monthlyEvents),
      );
    } catch (e) {
      debugPrint('Saving monthly events error: $e');
    }
  }

  void addMonthlyEvent(String type, {String value = ''}) {
    setState(() {
      monthlyEvents.add({
        'type': type,
        'date': DateTime.now().toIso8601String(),
        'value': value,
      });
    });

    saveMonthlyEvents();
  }

  // ==================== تحميل المهام ====================

  Future<void> loadTasks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedData = prefs.getString(tasksStorageKey);

      if (savedData == null) return;

      final decoded = jsonDecode(savedData);
      if (decoded is! List) return;

      final loadedTasks = <String>[];
      final loadedFinished = <bool>[];
      final loadedFeelings = <String>[];
      final loadedDates = <String>[];

      for (final item in decoded) {
        if (item is! Map) continue;

        loadedTasks.add(item['task']?.toString() ?? '');
        loadedFinished.add(item['finished'] == true);
        loadedFeelings.add(item['feeling']?.toString() ?? '');
        loadedDates.add(item['feelingDate']?.toString() ?? '');
      }

      if (!mounted) return;

      setState(() {
        myTasks = loadedTasks;
        isFinished = loadedFinished;
        taskFeelings = loadedFeelings;
        feelingDates = loadedDates;
      });
    } catch (e) {
      debugPrint('Loading tasks error: $e');
    }
  }

  Future<void> saveTasks() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final savedData = List.generate(myTasks.length, (index) {
        return {
          'task': myTasks[index],
          'finished': index < isFinished.length
              ? isFinished[index]
              : false,
          'feeling': index < taskFeelings.length
              ? taskFeelings[index]
              : '',
          'feelingDate': index < feelingDates.length
              ? feelingDates[index]
              : '',
        };
      });

      await prefs.setString(
        tasksStorageKey,
        jsonEncode(savedData),
      );
    } catch (e) {
      debugPrint('Saving tasks error: $e');
    }
  }

  // ==================== إضافة وحذف المهام ====================

  void addNewTask() {
    final task = myController.text.trim();
    if (task.isEmpty) return;

    setState(() {
      myTasks.add(task);
      isFinished.add(false);
      taskFeelings.add('');
      feelingDates.add('');
    });

    myController.clear();
    saveTasks();
    addMonthlyEvent('task_added');
  }

  void deleteTask(int index) {
    if (index < 0 || index >= myTasks.length) return;

    setState(() {
      myTasks.removeAt(index);
      isFinished.removeAt(index);
      taskFeelings.removeAt(index);
      feelingDates.removeAt(index);
    });

    saveTasks();
  }

  void toggleTask(int index, bool? value) {
    if (index < 0 || index >= isFinished.length) return;

    final wasFinished = isFinished[index];
    final nowFinished = value ?? false;

    setState(() {
      isFinished[index] = nowFinished;
    });

    saveTasks();

    if (!wasFinished && nowFinished) {
      addMonthlyEvent('task_completed');
    }
  }

  // ==================== جملة من القلب ====================

  Future<void> editTaskFeeling(int index) async {
    if (index < 0 || index >= taskFeelings.length) return;

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return TaskFeelingDialog(
          initialText: taskFeelings[index],
        );
      },
    );

    if (!mounted || result == null) return;
    if (index >= taskFeelings.length) return;

    setState(() {
      taskFeelings[index] = result;
      feelingDates[index] = result.isEmpty
          ? ''
          : DateTime.now().toIso8601String();
    });

    await saveTasks();

    if (result.isNotEmpty) {
      addMonthlyEvent('feeling_saved');
    }
  }

      // ==================== المشاعر اليومية ====================

  Future<void> loadMoods() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(moodsStorageKey);

      if (saved == null) return;

      final decoded = jsonDecode(saved);
      if (decoded is! Map) return;

      final result = <String, String>{};

      decoded.forEach((key, value) {
        result[key.toString()] = value.toString();
      });

      if (!mounted) return;

      setState(() {
        dailyMoods = result;
      });
    } catch (e) {
      debugPrint('Loading moods error: $e');
    }
  }

  Future<void> saveMoods() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString(
        moodsStorageKey,
        jsonEncode(dailyMoods),
      );
    } catch (e) {
      debugPrint('Saving moods error: $e');
    }
  }

  void selectMood(String mood) {
    final previousMood = dailyMoods[todayKey];

    setState(() {
      dailyMoods[todayKey] = mood;
    });

    saveMoods();

    // نسجل اليوم مرة واحدة فقط في إحصائيات المشاعر.
    if (previousMood == null) {
      addMonthlyEvent('mood_recorded', value: mood);
    } else {
      // تحديث الشعور المسجل في نفس اليوم.
      final today = DateTime.now();

      final index = monthlyEvents.lastIndexWhere((event) {
        if (event['type'] != 'mood_recorded') return false;

        try {
          final date = DateTime.parse(event['date'] ?? '');
          return date.year == today.year &&
              date.month == today.month &&
              date.day == today.day;
        } catch (_) {
          return false;
        }
      });

      if (index >= 0) {
        setState(() {
          monthlyEvents[index]['value'] = mood;
        });
        saveMonthlyEvents();
      } else {
        addMonthlyEvent('mood_recorded', value: mood);
      }
    }
  }

  // ==================== الذكريات ====================

  List<Map<String, String>> get historyEntries {
    final entries = <Map<String, String>>[];

    for (int i = 0; i < myTasks.length; i++) {
      if (i < taskFeelings.length &&
          taskFeelings[i].trim().isNotEmpty) {
        entries.add({
          'task': myTasks[i],
          'feeling': taskFeelings[i],
          'date': i < feelingDates.length
              ? feelingDates[i]
              : '',
        });
      }
    }

    return entries.reversed.toList();
  }

  // ==================== إحصائيات الشهور ====================

  Map<String, dynamic> monthlyStats(DateTime month) {
    final key = monthKey(month);

    final events = monthlyEvents.where((event) {
      final dateText = event['date'] ?? '';

      try {
        return monthKey(DateTime.parse(dateText)) == key;
      } catch (_) {
        return false;
      }
    }).toList();

    final added = events
        .where((event) => event['type'] == 'task_added')
        .length;

    final completed = events
        .where((event) => event['type'] == 'task_completed')
        .length;

    final feelings = events
        .where((event) => event['type'] == 'feeling_saved')
        .length;

    final moodEvents = events
        .where((event) => event['type'] == 'mood_recorded')
        .toList();

    final moodCounts = <String, int>{};

    for (final event in moodEvents) {
      final mood = event['value'] ?? '';
      if (mood.isNotEmpty) {
        moodCounts[mood] = (moodCounts[mood] ?? 0) + 1;
      }
    }

    String mostCommonMood = '';

    if (moodCounts.isNotEmpty) {
      mostCommonMood = moodCounts.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
    }

    return {
      'added': added,
      'completed': completed,
      'feelings': feelings,
      'moodDays': moodEvents.length,
      'mostMood': mostCommonMood,
    };
  }

  String monthName(DateTime date) {
    const months = [
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];

    return '${months[date.month - 1]} ${date.year}';
  }

  String differenceText(int current, int previous) {
    final difference = current - previous;

    if (difference > 0) {
      return 'زيادة $difference';
    }

    if (difference < 0) {
      return 'أقل ${difference.abs()}';
    }

    return 'نفس العدد';
  }

  // ==================== واجهة المقارنة الشهرية ====================

  Widget monthlyComparisonCard() {
    final now = DateTime.now();

    final previousMonth = DateTime(
      now.year,
      now.month - 1,
      1,
    );

    final current = monthlyStats(now);
    final previous = monthlyStats(previousMonth);

    final textColor = widget.isDark ? Colors.white : lightText;
    final accent = widget.isDark ? darkAccent : lightPrimary;

    Widget statRow(
      String title,
      String key,
      IconData icon,
    ) {
      final currentValue = current[key] as int;
      final previousValue = previous[key] as int;

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Icon(icon, color: accent, size: 22),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$currentValue',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                Text(
                  'السابق: $previousValue',
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.compare_arrows, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'أنا زمان وأنا دلوقتي',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              'مقارنة بين ${monthName(now)} و${monthName(previousMonth)}',
              style: TextStyle(
                color: textColor.withValues(alpha: 0.7),
                fontSize: 12,
              ),
            ),
            const Divider(height: 24),
            statRow(
              'المهام المضافة',
              'added',
              Icons.add_task,
            ),
            statRow(
              'المهام المنجزة',
              'completed',
              Icons.task_alt,
            ),
            statRow(
              'جمل من القلب',
              'feelings',
              Icons.favorite_border,
            ),
            statRow(
              'أيام تسجيل المشاعر',
              'moodDays',
              Icons.mood,
            ),
            const Divider(height: 20),
            Text(
              'الشعور الأكثر تكرارًا',
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              (current['mostMood'] as String).isEmpty
                  ? 'لم تسجل مشاعر هذا الشهر بعد.'
                  : current['mostMood'] as String,
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'التغيير في المهام المنجزة: '
              '${differenceText(
                current['completed'] as int,
                previous['completed'] as int,
              )}',
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'الأرقام بتسجل من وقت تفعيل الميزة، '
              'ومش بتعيد حساب أحداث الشهور السابقة.',
              style: TextStyle(
                color: Colors.grey,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== أرشيف الشهور ====================

  Widget monthlyArchiveCard() {
    final textColor = widget.isDark ? Colors.white : lightText;
    final now = DateTime.now();

    final availableMonths = <DateTime>[];

    for (final event in monthlyEvents) {
      try {
        final date = DateTime.parse(event['date'] ?? '');
        final month = DateTime(date.year, date.month, 1);

        if (!availableMonths.any(
          (item) => monthKey(item) == monthKey(month),
        )) {
          availableMonths.add(month);
        }
      } catch (_) {}
    }

    availableMonths.sort((a, b) => b.compareTo(a));

    if (!availableMonths.any(
      (item) => monthKey(item) == monthKey(now),
    )) {
      availableMonths.insert(
        0,
        DateTime(now.year, now.month, 1),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'أرشيف الشهور',
              style: TextStyle(
                color: textColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            if (availableMonths.length == 1)
              Text(
                'هيظهر سجل الشهور هنا مع مرور الوقت.',
                style: TextStyle(color: textColor),
              ),
            ...availableMonths.map((month) {
              final stats = monthlyStats(month);

              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_month),
                title: Text(
                  monthName(month),
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  'إنجازات: ${stats['completed']}'
                  ' • جمل: ${stats['feelings']}'
                  ' • مشاعر: ${stats['moodDays']}',
                ),
                trailing: const Icon(Icons.chevron_left),
                onTap: () {
                  showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(monthName(month)),
                      content: Text(
                        'المهام المضافة: ${stats['added']}\n'
                        'المهام المنجزة: ${stats['completed']}\n'
                        'جمل من القلب: ${stats['feelings']}\n'
                        'أيام المشاعر: ${stats['moodDays']}\n'
                        'الشعور الأكثر تكرارًا: '
                        '${(stats['mostMood'] as String).isEmpty ? 'لا يوجد' : stats['mostMood']}',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () =>
                              Navigator.pop(dialogContext),
                          child: const Text('إغلاق'),
                        ),
                      ],
                    ),
                  );
                },
              );
            }),
          ],
        ),
      ),
    );
  }
      // ==================== الواجهة الرئيسية ====================

  @override
  void dispose() {
    myController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titles = pageTitles;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          systemNavigationBarColor:
              widget.isDark ? darkBackground : lightBackground,
          systemNavigationBarIconBrightness:
              widget.isDark ? Brightness.light : Brightness.dark,
          statusBarColor: Colors.transparent,
          statusBarIconBrightness:
              widget.isDark ? Brightness.light : Brightness.dark,
        ),
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              titles[selectedIndex],
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 22,
              ),
            ),
            actions: [
              IconButton(
                onPressed: widget.onThemeChanged,
                tooltip: widget.isDark
                    ? 'الوضع الفاتح'
                    : 'الوضع الداكن',
                icon: Icon(
                  widget.isDark
                      ? Icons.light_mode
                      : Icons.dark_mode,
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: IndexedStack(
              index: selectedIndex,
              children: [
                tasksPage(),
                myFeelingsPage(),
                memoriesPage(),
                settingsPage(),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: (index) {
              setState(() {
                selectedIndex = index;
              });
            },
            backgroundColor:
                widget.isDark ? darkCards : Colors.white,
            indicatorColor: widget.isDark
                ? darkPrimary.withValues(alpha: 0.35)
                : lightPrimary.withValues(alpha: 0.15),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.check_circle_outline),
                selectedIcon: Icon(Icons.check_circle),
                label: 'مهامي',
              ),
              NavigationDestination(
                icon: Icon(Icons.palette_outlined),
                selectedIcon: Icon(Icons.palette),
                label: 'أنا ومهامي',
              ),
              NavigationDestination(
                icon: Icon(Icons.favorite_border),
                selectedIcon: Icon(Icons.favorite),
                label: 'ذكرياتي',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'الإعدادات',
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== صفحة المهام ====================

  Widget tasksPage() {
    final dark = widget.isDark;
    final textColor = dark ? Colors.white : lightText;
    final primaryColor = dark ? darkAccent : lightPrimary;

    final doneCount =
        isFinished.where((element) => element).length;

    final phrasesCount =
        taskFeelings.where((element) => element.trim().isNotEmpty).length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: myController,
                  onSubmitted: (_) => addNewTask(),
                  style: TextStyle(
                    color: textColor,
                    fontSize: 17,
                  ),
                  decoration: InputDecoration(
                    hintText: 'اكتب مهمة جديدة...',
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: addNewTask,
                style: ElevatedButton.styleFrom(
                  backgroundColor: dark ? darkPrimary : lightPrimary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    vertical: 16,
                    horizontal: 18,
                  ),
                ),
                child: const Text(
                  'إضافة',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'عندك ${myTasks.length} مهمة',
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'أنجزت $doneCount',
                style: const TextStyle(
                  color: completedColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        if (phrasesCount > 0)
          Padding(
            padding: const EdgeInsets.only(
              right: 15,
              left: 15,
              top: 8,
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                'كتبت $phrasesCount جملة',
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Expanded(
          child: myTasks.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.task_alt,
                        size: 70,
                        color: primaryColor,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'ابدأ من هنا',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'أضف أول مهمة وابدأ يومك',
                        style: TextStyle(color: textColor),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 12),
                  itemCount: myTasks.length,
                  itemBuilder: (context, index) {
                    final finished = isFinished[index];
                    final feeling = taskFeelings[index];

                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        leading: Checkbox(
                          value: finished,
                          activeColor: completedColor,
                          onChanged: (value) =>
                              toggleTask(index, value),
                        ),
                        title: Text(
                          myTasks[index],
                          style: TextStyle(
                            color: finished
                                ? completedColor
                                : textColor,
                            fontWeight: finished
                                ? FontWeight.bold
                                : FontWeight.normal,
                            decoration: finished
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        subtitle: feeling.isNotEmpty
                            ? Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  feeling,
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            : null,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.favorite_border,
                                size: 20,
                              ),
                              onPressed: () =>
                                  editTaskFeeling(index),
                              tooltip: 'جملة من القلب',
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: Colors.redAccent,
                              ),
                              onPressed: () => deleteTask(index),
                              tooltip: 'حذف',
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ==================== أنا ومهامي ====================

  Widget myFeelingsPage() {
    final dark = widget.isDark;
    final textColor = dark ? Colors.white : lightText;
    final todayMood = dailyMoods[todayKey];

    final moodOptions = [
      {'name': 'مبسوط', 'emoji': '😊', 'color': '#F4C95D'},
      {'name': 'هادئ', 'emoji': '😌', 'color': '#82C9B8'},
      {'name': 'متحمس', 'emoji': '⚡', 'color': '#E9A66B'},
      {'name': 'متعب', 'emoji': '😴', 'color': '#9CAED1'},
      {'name': 'متوتر', 'emoji': '😟', 'color': '#C99BB8'},
      {'name': 'عادي', 'emoji': '🙂', 'color': '#AEB9B5'},
    ];

    final now = DateTime.now();

    final weekDays = List.generate(7, (index) {
      final date = now.subtract(Duration(days: 6 - index));
      final key = '${date.year}-${date.month}-${date.day}';

      return {
        'date': date,
        'mood': dailyMoods[key] ?? '',
      };
    });

    final moodCounts = <String, int>{};

    for (final day in weekDays) {
      final mood = day['mood'] as String;
      if (mood.isNotEmpty) {
        moodCounts[mood] = (moodCounts[mood] ?? 0) + 1;
      }
    }

    String mostCommonMood = '';

    if (moodCounts.isNotEmpty) {
      mostCommonMood = moodCounts.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
    }

    Color moodColor(String mood) {
      final found = moodOptions.firstWhere(
        (item) => item['name'] == mood,
        orElse: () => {'color': '#AEB9B5'},
      );

      final value = found['color']!.replaceFirst('#', '');

      return Color(int.parse('FF$value', radix: 16));
    }

    String moodEmoji(String mood) {
      final found = moodOptions.firstWhere(
        (item) => item['name'] == mood,
        orElse: () => {'emoji': '•'},
      );

      return found['emoji']!;
    }

    return ListView(
      padding: const EdgeInsets.all(15),
      children: [
        Text(
          'إحساسك النهارده عامل إيه؟',
          style: TextStyle(
            color: textColor,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'اختار الشعور الأقرب ليك. مفيش شعور صح أو غلط.',
          style: TextStyle(color: textColor),
        ),
        const SizedBox(height: 18),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: moodOptions.length,
          gridDelegate:
              const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.15,
          ),
          itemBuilder: (context, index) {
            final mood = moodOptions[index];
            final name = mood['name']!;
            final selected = todayMood == name;

            return InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: () => selectMood(name),
              child: Container(
                decoration: BoxDecoration(
                  color: moodColor(name).withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: selected
                        ? moodColor(name)
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      mood['emoji']!,
                      style: const TextStyle(fontSize: 27),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      name,
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (selected)
                      const Icon(
                        Icons.check_circle,
                        size: 17,
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 25),
        Text(
          'ألوان الأسبوع',
          style: TextStyle(
            color: textColor,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: weekDays.map((day) {
                final date = day['date'] as DateTime;
                final mood = day['mood'] as String;

                return Column(
                  children: [
                    Text(
                      const [
                        'إث',
                        'ث',
                        'أر',
                        'خ',
                        'ج',
                        'س',
                        'ح',
                      ][date.weekday - 1],
                      style: TextStyle(
                        color: textColor,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: mood.isEmpty
                          ? Colors.grey.withValues(alpha: 0.2)
                          : moodColor(mood),
                      child: Text(
                        mood.isEmpty ? '·' : moodEmoji(mood),
                        style: const TextStyle(fontSize: 15),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ملخص الأسبوع',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'سجلت مشاعرك في ${moodCounts.values.fold<int>(0, (a, b) => a + b)} أيام من آخر 7 أيام.',
                  style: TextStyle(color: textColor),
                ),
                const SizedBox(height: 7),
                Text(
                  mostCommonMood.isEmpty
                      ? 'لسه مفيش شعور متكرر مسجل.'
                      : 'الشعور الأكثر تكرارًا: $mostCommonMood ${moodEmoji(mostCommonMood)}',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // المقارنة الشهرية الجديدة.
        monthlyComparisonCard(),

        const SizedBox(height: 12),

        // أرشيف الشهور.
        monthlyArchiveCard(),

        const SizedBox(height: 18),
      ],
    );
  }

  // ==================== ذكرياتي ====================

  Widget memoriesPage() {
    final entries = historyEntries;
    final textColor = widget.isDark ? Colors.white : lightText;

    if (entries.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.favorite_border,
              size: 65,
              color: widget.isDark ? darkAccent : lightPrimary,
            ),
            const SizedBox(height: 12),
            Text(
              'لسه مفيش حاجة مكتوبة هنا',
              style: TextStyle(
                color: textColor,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'اكتب جملة من قلبك مع أي مهمة.',
              style: TextStyle(color: textColor),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];

        return Card(
          margin: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 6,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          child: ListTile(
            leading: const Icon(
              Icons.favorite,
              color: Colors.pinkAccent,
            ),
            title: Text(
              entry['task'] ?? '',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text(entry['feeling'] ?? ''),
            ),
            trailing: Text(
              formatDate(entry['date'] ?? ''),
              style: const TextStyle(
                fontSize: 11,
                color: Colors.grey,
              ),
            ),
          ),
        );
      },
    );
  }

  String formatDate(String iso) {
    if (iso.isEmpty) return 'بدون تاريخ';

    try {
      final date = DateTime.parse(iso);
      return '${date.day}/${date.month}/${date.year}';
    } catch (_) {
      return 'بدون تاريخ';
    }
  }

  // ==================== الإعدادات ====================

  Widget settingsPage() {
    final dark = widget.isDark;
    final textColor = dark ? Colors.white : lightText;

    return ListView(
      padding: const EdgeInsets.all(15),
      children: [
        Card(
          child: SwitchListTile(
            title: Text(
              'الوضع الداكن',
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Text(
              'تغيير مظهر التطبيق',
              style: TextStyle(color: textColor),
            ),
            secondary: Icon(
              dark ? Icons.dark_mode : Icons.light_mode,
              color: dark ? darkAccent : lightPrimary,
            ),
            value: dark,
            onChanged: (_) => widget.onThemeChanged(),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.notifications_active_outlined,
            ),
            title: Text(
              'التذكيرات اليومية',
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Text(
              'إعادة جدولة التذكيرات اليومية',
              style: TextStyle(color: textColor),
            ),
            trailing: const Icon(Icons.refresh),
            onTap: () async {
              await scheduleAllNotifications();

              if (!mounted) return;

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تمت إعادة جدولة التذكيرات'),
                ),
              );
            },
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(
              'عن تطبيق مهامي',
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Text(
              'تطبيق بسيط لتنظيم يومك وتسجيل تجربتك.',
              style: TextStyle(color: textColor),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: Text(
            'مهامي | كل يوم خطوة جديدة',
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

class TaskFeelingDialog extends StatefulWidget {
  final String initialText;

  const TaskFeelingDialog({
    super.key,
    required this.initialText,
  });

  @override
  State<TaskFeelingDialog> createState() =>
      _TaskFeelingDialogState();
}

class _TaskFeelingDialogState extends State<TaskFeelingDialog> {
  late final TextEditingController controller;

  @override
  void initState() {
    super.initState();
    controller = TextEditingController(
      text: widget.initialText,
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: const Text(
          'قول اللي حسيت بيه',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('حسيت بإيه وانت بتعمل المهمة دي؟'),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              maxLines: 3,
              maxLength: 120,
              decoration: const InputDecoration(
                hintText: 'مثال: كنت مبسوط وأنا بعملها',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop<String>();
            },
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop<String>(
                controller.text.trim(),
              );
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}

