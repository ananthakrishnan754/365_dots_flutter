import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/task_provider.dart';
import '../widgets/dots_grid.dart';
import '../widgets/glass_pill.dart';
import '../models/task.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final taskProvider = Provider.of<TaskProvider>(context);
    final now = DateTime.now();
    final dateStr = DateFormat('EEE, MMM d').format(now);
    final timeStr = DateFormat('h:mm').format(now); // User requested time on lockscreen, but maybe useful here too.

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 20),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          timeStr,
                          style: const TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.w100, // Thin
                            color: Color(0xFFDDDDDD),
                          ),
                        ),
                        Text(
                          dateStr,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w300,
                            color: Color(0xFFAAAAAA),
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      onPressed: () {
                         Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
                      },
                      icon: const Icon(Icons.settings, color: Colors.white54),
                      tooltip: "Customization",
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 40),
              
              // Progress Grid
              Padding(
                 padding: const EdgeInsets.symmetric(vertical: 20),
                 child: DotsGrid(completedIndices: taskProvider.completedDays),
              ),
              
              const SizedBox(height: 40),
              
              // Tasks
              ...taskProvider.tasks.asMap().entries.map((entry) {
                final int index = entry.key;
                final Task task = entry.value;
                return GlassPill(
                  onTap: () => taskProvider.toggleTask(index),
                  onLongPress: () => taskProvider.removeTask(index),
                  child: Row(
                    children: [
                      Text(
                        task.title,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w300,
                          color: task.isCompleted 
                               ? Colors.white.withOpacity(0.3) 
                               : const Color(0xFFF5F5F5),
                          decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      const Spacer(),
                      if (task.isCompleted)
                         const Icon(Icons.check, color: Colors.white30, size: 20),
                    ],
                  ),
                );
              }).toList(),

              // Add Task Button (if < 3)
              if (taskProvider.tasks.length < 3)
                Padding(
                  padding: const EdgeInsets.only(bottom: 40, top: 10),
                  child: IconButton(
                    onPressed: () => _showAddTaskDialog(context),
                    icon: const Icon(Icons.add, color: Colors.white54, size: 32),
                  ),
                )
              else
                const SizedBox(height: 80), // Padding if full
            ],
          ),
        ),
      ),
    );
  }

  void _showAddTaskDialog(BuildContext context) {
    final TextEditingController controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text("New Task", style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: "What must be done today?",
            hintStyle: TextStyle(color: Colors.white38),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white38)),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel", style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Provider.of<TaskProvider>(context, listen: false).addTask(controller.text.trim());
                Navigator.pop(context);
              }
            },
            child: const Text("Add", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
