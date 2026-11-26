import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

const Color lightBackground = Color(0xFFFEFAF4);
const Color lightPrimary = Color(0xFF397A9B);
const Color lightText = Color(0xFF243B53);

const Color darkBackground = Color(0xFF14212B);
const Color darkCards = Color(0xFF203247);
const Color darkPrimary = Color(0xFF397A9B);
const Color darkAccent = Color(0xFFA0D6E8);

const Color completedColor = Color(0xFFF2EAD6);

final FlutterLocalNotificationsPlugin notifications =
    FlutterLocalNotificationsPlugin();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeNotifications();
  runApp(const MahamyApp());
}

Future<void> initializeNotifications() async {
  tz.initializeTimeZones();
  try {
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  } catch (_) {}

  const AndroidInitializationSettings androidSettings =
      AndroidInitializationSettings('@mipmap/ic_launcher');
  const InitializationSettings settings =
      InitializationSettings(android: androidSettings);
  await notifications.initialize(settings);

  final androidPlugin = notifications
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
  await androidPlugin?.requestNotificationsPermission();
  await scheduleAllNotifications();
}

Future<void> scheduleAllNotifications() async {
  await notifications.cancelAll();

  final List<Map<String, String>> reminds = [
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

  const List<int> remindHours = [7, 9, 11, 13, 15, 17, 19, 21, 22];
  final now = tz.TZDateTime.now(tz.local);

  for (int i = 0; i < reminds.length; i++) {
    final int hour = remindHours[i];
    var scheduledTime =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour);
    if (scheduledTime.isBefore(now)) {
      scheduledTime = scheduledTime.add(const Duration(days: 1));
    }
    await notifications.zonedSchedule(
      100 + i,
      reminds[i]['title'],
      reminds[i]['body'],
      scheduledTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminders',
          'تذكيرات يومية',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }
}

class MahamyApp extends StatefulWidget {
  const MahamyApp({super.key});
  @override
  State<MahamyApp> createState() => _MahamyAppState();
}

class _MahamyAppState extends State<MahamyApp> {
  bool isDark = false;
  void changeTheme() => setState(() => isDark = !isDark);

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
            seedColor: lightPrimary, brightness: Brightness.light),
        appBarTheme: const AppBarTheme(
            backgroundColor: lightBackground,
            foregroundColor: lightText,
            centerTitle: true),
        cardTheme: const CardTheme(color: Colors.white, elevation: 1),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: darkBackground,
        colorScheme: ColorScheme.fromSeed(
            seedColor: darkPrimary, brightness: Brightness.dark),
        appBarTheme: const AppBarTheme(
            backgroundColor: darkBackground,
            foregroundColor: darkAccent,
            centerTitle: true),
        cardTheme: const CardTheme(color: darkCards, elevation: 1),
      ),
      home: HomePage(isDark: isDark, onThemeChanged: changeTheme),
    );
  }
}

class HomePage extends StatefulWidget {
  final bool isDark;
  final VoidCallback onThemeChanged;
  const HomePage(
      {super.key, required this.isDark, required this.onThemeChanged});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<String> myTasks = [];
  List<bool> isFinished = [];
  List<String> taskFeelings = [];
  List<String> feelingDates = [];
  final TextEditingController myController = TextEditingController();
  static const String tasksStorageKey = 'mahamy_saved_tasks';

  @override
  void initState() {
    super.initState();
    loadTasks();
  }

  Future<void> loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final savedData = prefs.getString(tasksStorageKey);
    if (savedData == null) return;
    try {
      final List<dynamic> decodedData = jsonDecode(savedData);
      final loadedTasks = <String>[];
      final loadedFinished = <bool>[];
      final loadedFeelings = <String>[];
      final loadedDates = <String>[];
      for (final item in decodedData) {
        loadedTasks.add(item['task']?.toString() ?? '');
        loadedFinished.add(item['finished'] == true);
        loadedFeelings.add(item['feeling']?.toString() ?? '');
        loadedDates.add(item['feelingDate']?.toString() ?? '');
      }
      setState(() {
        myTasks = loadedTasks;
        isFinished = loadedFinished;
        taskFeelings = loadedFeelings;
        feelingDates = loadedDates;
      });
    } catch (e) {
      debugPrint('error: $e');
    }
  }

  Future<void> saveTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final savedData = List.generate(myTasks.length, (index) {
      return {
        'task': myTasks[index],
        'finished': isFinished[index],
        'feeling': taskFeelings[index],
        'feelingDate': feelingDates[index],
      };
    });
    await prefs.setString(tasksStorageKey, jsonEncode(savedData));
  }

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
    setState(() => isFinished[index] = value ?? false);
    saveTasks();
  }

  Future<void> editTaskFeeling(int index) async {
    if (index < 0 || index >= taskFeelings.length) return;
    final controller = TextEditingController(text: taskFeelings[index]);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('قول اللي حسيت بيه',
              style: TextStyle(fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('حسيت بايه وانت بتعمل المهمة دي؟'),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                autofocus: true,
                maxLines: 3,
                maxLength: 120,
                decoration: const InputDecoration(
                  hintText: 'مثال: كنت مبسوط وانا بعملها',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('إلغاء')),
            TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, controller.text.trim()),
                child: const Text('حفظ')),
          ],
        ),
      ),
    );
    controller.dispose();
    if (!mounted || result == null || result.isEmpty) return;
    setState(() {
      taskFeelings[index] = result;
      feelingDates[index] =
          result.isEmpty ? '' : DateTime.now().toIso8601String();
    });
    saveTasks();
  }

  void openFeelingsHistory() {
    final List<Map<String, String>> entries = [];
    for (int i = 0; i < myTasks.length; i++) {
      if (taskFeelings[i].trim().isNotEmpty) {
        entries.add({
          'task': myTasks[i],
          'feeling': taskFeelings[i],
          'date': feelingDates[i]
        });
      }
    }
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (context) => FeelingsHistoryPage(entries: entries)));
  }

  @override
  void dispose() {
    myController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = widget.isDark;
    final Color textColor = dark ? Colors.white : lightText;
    final Color primaryColor = dark ? darkCards : lightPrimary;
    final Color basicColor = dark ? Colors.white : lightPrimary;
    final int doneCount = isFinished.where((e) => e == true).length;
    final int phrasesCount =
        taskFeelings.where((e) => e.trim().isNotEmpty).length;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('مهامي',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 23)),
          actions: [
            IconButton(
                onPressed: openFeelingsHistory,
                tooltip: 'مشاعري وذكرياتي',
                icon: const Icon(Icons.favorite_outline, size: 25)),
            IconButton(
                onPressed: widget.onThemeChanged,
                tooltip: dark ? 'الوضع الفاتح' : 'الوضع الداكن',
                icon: Icon(dark ? Icons.light_mode : Icons.dark_mode,
                    size: 25)),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: myController,
                      onSubmitted: (_) => addNewTask(),
                      style: TextStyle(color: textColor, fontSize: 18),
                      decoration: InputDecoration(
                        hintText: 'اكتب مهمة جديدة...',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: addNewTask,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: dark ? darkBackground : Colors.white,
                        padding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 18)),
                    child: const Text('إضافة',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('عندك ${myTasks.length} مهمة',
                      style: TextStyle(
                          color: textColor, fontWeight: FontWeight.bold)),
                  Text('أنجزت $doneCount',
                      style: const TextStyle(color: completedColor)),
                ],
              ),
            ),
            if (phrasesCount > 0)
              Padding(
                padding:
                    const EdgeInsets.only(right: 15, left: 15, top: 8),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text('كتبت $phrasesCount جملة',
                      style: TextStyle(
                          color: basicColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 13)),
                ),
              ),
            const SizedBox(height: 10),
            if (myTasks.isEmpty)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.task_alt, size: 70, color: primaryColor),
                  const SizedBox(height: 12),
                  Text('ابدأ من هنا',
                      style: TextStyle(
                          color: textColor,
                          fontSize: 19,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('أضف أول مهمة وابدأ يومك',
                      style: TextStyle(color: textColor, fontSize: 14)),
                ],
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: myTasks.length,
                  itemBuilder: (context, index) {
                    final bool finished = isFinished[index];
                    final String feeling = taskFeelings[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        leading: Checkbox(
                            value: finished,
                            activeColor: completedColor,
                            checkColor: Colors.white,
                            onChanged: (value) => toggleTask(index, value)),
                        title: Text(myTasks[index],
                            style: TextStyle(
                                color: finished ? completedColor : textColor,
                                fontWeight: finished
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                decoration: finished
                                    ? TextDecoration.lineThrough
                                    : null)),
                        subtitle: feeling.isNotEmpty
                            ? Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(feeling,
                                    style: TextStyle(
                                        color: primaryColor, fontSize: 13)),
                              )
                            : null,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                                icon: const Icon(Icons.favorite_border,
                                    size: 20),
                                onPressed: () => editTaskFeeling(index),
                                tooltip: 'جملة من القلب'),
                            IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 20, color: Colors.redAccent),
                                onPressed: () => deleteTask(index),
                                tooltip: 'حذف'),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class FeelingsHistoryPage extends StatelessWidget {
  final List<Map<String, String>> entries;
  const FeelingsHistoryPage({super.key, required this.entries});

  String formatDate(String iso) {
    if (iso.isEmpty) return '';
    try {
      final d = DateTime.parse(iso);
      return '${d.day}/${d.month}/${d.year}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
            title: const Text('ذكرياتي',
                style: TextStyle(fontWeight: FontWeight.bold))),
        body: entries.isEmpty
            ? const Center(
                child: Text('لسه مفيش حاجة مكتوبة هنا',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16)))
            : ListView.builder(
                itemCount: entries.length,
                itemBuilder: (context, i) {
                  final e = entries[i];
                  return Card(
                    margin: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    child: ListTile(
                      title: Text(e['task'] ?? '',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold)),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(e['feeling'] ?? ''),
                      ),
                      trailing: Text(formatDate(e['date'] ?? ''),
                          style: const TextStyle(
                              fontSize: 12, color: Colors.grey)),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
