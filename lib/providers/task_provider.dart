import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../models/task.dart';

class TaskProvider extends ChangeNotifier {
  List<Task> _tasks = [];
  Map<int, double> _dotIntensities = {}; // Day Index -> Intensity (0.0 - 1.0)
  
  // Customization Props
  double _pillPosition = 0.4; // Default relative Y position
  double _gridPosition = 0.6; // Default relative Y position
  String? _backgroundImagePath;
  String? _espIp = '192.168.1.50';

  static const platform = MethodChannel('com.dots365.dots365/wallpaper');

  List<Task> get tasks => _tasks;
  Map<int, double> get dotIntensities => _dotIntensities;
  double get pillPosition => _pillPosition;
  double get gridPosition => _gridPosition;
  String? get backgroundImagePath => _backgroundImagePath;
  String? get espIp => _espIp;

  // Legacy getter compatibility
  Set<int> get completedDays => _dotIntensities.keys.where((k) => (_dotIntensities[k] ?? 0) >= 0.99).toSet();

  TaskProvider() {
    _load();
    // Schedule notification on app launch (or update it)
    _scheduleNativeNotification();
  }
  
  Future<void> setPillPosition(double val, {bool save = true}) async {
      _pillPosition = val;
      notifyListeners();
      if (save) await _save();
  }

  Future<void> setGridPosition(double val, {bool save = true}) async {
      _gridPosition = val;
      notifyListeners();
      if (save) await _save();
  }

  Future<void> pickBackgroundImage() async {
      final picker = ImagePicker();
      // Resize at source to prevent OOM in Flutter and Native
      final XFile? image = await picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1080,
          maxHeight: 1920,
          imageQuality: 85,
      );
      
      if (image != null) {
          final directory = await getApplicationDocumentsDirectory();
          final String path = directory.path;
          final String fileName = 'background.jpg'; 
          
          final File newImage = File('$path/$fileName');
          if (await newImage.exists()) {
              await newImage.delete();
          }
          
          await File(image.path).copy(newImage.path);
          
          _backgroundImagePath = newImage.path;
          notifyListeners();
          await _save();
      }
  }

  Future<void> clearBackgroundImage() async {
      _backgroundImagePath = null;
      notifyListeners();
      await _save();
  }

  Future<void> setEspIp(String val, {bool save = true}) async {
      _espIp = val;
      notifyListeners();
      if (save) await _save();
  }

  Future<void> setWallpaper() async {
      await _save(); // Ensure latest state is attempted to be flushed to disk
      try {
        await platform.invokeMethod('setWallpaper', {
          'pill_position': _pillPosition,
          'grid_position': _gridPosition,
        });
      } catch (e) {
        print("Failed to set wallpaper: $e");
      }
  }

  Future<void> _scheduleNativeNotification() async {
    try {
      await platform.invokeMethod('scheduleNotification');
    } catch (e) {
      print("Failed to schedule notification: $e");
    }
  }

  int _getDayOfYear() {
    final now = DateTime.now();
    final firstDay = DateTime(now.year, 1, 1);
    return now.difference(firstDay).inDays;
  }

  Future<void> _load() async {
    try {
        final prefs = await SharedPreferences.getInstance();
        
        final String? tasksJson = prefs.getString('daily_tasks');
        if (tasksJson != null) {
          try {
              final List<dynamic> decoded = jsonDecode(tasksJson);
              _tasks = decoded.map((e) => Task.fromJson(e)).toList();
          } catch(e) {
              print("Corrupt tasks JSON: $e");
              _tasks = [];
          }
        } else {
          _tasks = [];
        }
        
        final int lastDay = prefs.getInt('last_opened_day') ?? -1;
        final int currentDay = _getDayOfYear();
        
        if (lastDay != currentDay) {
          _tasks.clear(); 
          prefs.setInt('last_opened_day', currentDay);
        }
        
        // Load Customization
        _pillPosition = prefs.getDouble('pill_position') ?? 0.4;
        _gridPosition = prefs.getDouble('grid_position') ?? 0.6;
        _backgroundImagePath = prefs.getString('background_image_path');
        _espIp = prefs.getString('esp_ip') ?? '192.168.1.50';

        // Validate Image Path exists
        if (_backgroundImagePath != null) {
            final f = File(_backgroundImagePath!);
            if (!await f.exists()) {
                _backgroundImagePath = null;
                // Don't save yet, just correct local state
            }
        }

        // Load Intensities
        final String intensitiesJson = prefs.getString('dot_intensities') ?? "";
        if (intensitiesJson.isNotEmpty) {
            try {
                final Map<String, dynamic> decoded = jsonDecode(intensitiesJson);
                _dotIntensities = decoded.map((k, v) => MapEntry(int.parse(k), (v as num).toDouble()));
            } catch(e) {
                print("Error decoding intensities: $e");
            }
        }
    } catch (e) {
        print("CRITICAL Load Error: $e");
        // Reset state to safe defaults
        _tasks = [];
    }
    
    notifyListeners();
  }

  Future<void> addTask(String title) async {
    if (_tasks.length >= 3) return;
    _tasks.add(Task(title: title));
    await _save();
  }
  
  Future<void> toggleTask(int index) async {
    if (index < 0 || index >= _tasks.length) return;
    _tasks[index].isCompleted = !_tasks[index].isCompleted;
    await _save();
  }
  
  Future<void> removeTask(int index) async {
    if (index < 0 || index >= _tasks.length) return;
    _tasks.removeAt(index);
    await _save();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    final currentDay = _getDayOfYear();
    
    prefs.setString('daily_tasks', jsonEncode(_tasks.map((e) => e.toJson()).toList()));
    prefs.setInt('last_opened_day', currentDay);
    
    // Calculate Intensity for today
    if (_tasks.isEmpty) {
         _dotIntensities[currentDay] = 0.0;
    } else {
         int completedCount = _tasks.where((t) => t.isCompleted).length;
         _dotIntensities[currentDay] = completedCount / _tasks.length;
    }
    
    // Save Customization
    await prefs.setDouble('pill_position', _pillPosition);
    await prefs.setDouble('grid_position', _gridPosition);
    if (_backgroundImagePath != null) {
        final f = File(_backgroundImagePath!);
        if (await f.exists()) {
             await prefs.setString('background_image_path', _backgroundImagePath!);
        } else {
             await prefs.remove('background_image_path');
        }
    } else {
        await prefs.remove('background_image_path');
    }
    
    if (_espIp != null && _espIp!.isNotEmpty) {
        await prefs.setString('esp_ip', _espIp!);
    } else {
        await prefs.remove('esp_ip');
    }
    
    // Save Intensities
    final Map<String, double> exportMap = _dotIntensities.map((k, v) => MapEntry(k.toString(), v));
    await prefs.setString('dot_intensities', jsonEncode(exportMap));
    
    // Save incomplete tasks for Native Pill
    final incomplete = _tasks.where((t) => !t.isCompleted).toList();
    
    // Clean old
    for(int i=0; i<10; i++) await prefs.remove('task_$i');
    
    for (int i = 0; i < incomplete.length; i++) {
       await prefs.setString('task_$i', incomplete[i].title);
    }
    await prefs.setInt('task_count', incomplete.length);
    
    notifyListeners();
    
    // Send to AuroraDesk ESP8266 asynchronously
    _updateEspTask();
    
    print("Saving - Pill: $_pillPosition, Grid: $_gridPosition");
    try {
      await platform.invokeMethod('updateWallpaper', {
          'pill_position': _pillPosition,
          'grid_position': _gridPosition,
          'task_count': _tasks.where((t) => !t.isCompleted).length,
          // We can pass tasks if we want, but let's start with positions which often fail
      });
    } catch (e) {
      print("Failed to notify native: $e");
    }
  }

  Future<void> _updateEspTask() async {
    if (_espIp == null || _espIp!.isEmpty) return;
    
    final incomplete = _tasks.where((t) => !t.isCompleted).toList();
    String taskText = incomplete.isNotEmpty ? incomplete.first.title : "";
    
    String ip = _espIp!;
    if (!ip.startsWith('http://') && !ip.startsWith('https://')) {
      ip = 'http://$ip';
    }
    
    try {
      final url = Uri.parse('$ip/task?val=${Uri.encodeComponent(taskText)}');
      final request = await HttpClient().postUrl(url);
      final response = await request.close();
      await response.drain(); // Consume response body
      print("ESP updated: ${response.statusCode}");
    } catch (e) {
      print("Failed to update ESP: $e");
    }
  }
}
