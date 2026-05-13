import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/task_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _ipController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<TaskProvider>(context, listen: false);
      if (provider.espIp != null) {
        _ipController.text = provider.espIp!;
      }
    });
  }

  @override
  void dispose() {
    _ipController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<TaskProvider>(context);
    final size = MediaQuery.of(context).size;
    
    // Calculate pixels from relative values
    // Using a fixed preview height to simulate screen ratio
    final double previewHeight = size.height * 0.7;
    final double previewWidth = size.width * 0.85;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text("Visual Editor", style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white70),
        actions: [
            TextButton(
                onPressed: () => provider.setWallpaper(),
                child: const Text("APPLY", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            )
        ],
      ),
      body: Column(
        children: [
           Padding(
             padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
             child: const Text(
               "Drag elements to position them.",
               style: TextStyle(color: Colors.white54, fontSize: 14),
             ),
           ),
           Expanded(
             child: Center(
               child: Container(
                 width: previewWidth,
                 height: previewHeight,
                 decoration: BoxDecoration(
                   border: Border.all(color: Colors.white24, width: 2),
                   borderRadius: BorderRadius.circular(16),
                   // Background Image Preview
                   image: provider.backgroundImagePath != null 
                       ? DecorationImage(
                           image: ResizeImage(
                               FileImage(File(provider.backgroundImagePath!)), 
                               width: 800 // Preview doesn't need full res
                           ),
                           fit: BoxFit.cover,
                           colorFilter: ColorFilter.mode(Colors.black.withOpacity(0.4), BlendMode.darken),
                           onError: (exception, stackTrace) {
                               // If image fails, clear it to rescue the app state?
                               // provider.clearBackgroundImage(); // Cannot call during build safely
                               print("Error loading preview image: $exception");
                           }
                         )
                       : null,
                   color: provider.backgroundImagePath == null ? Colors.black : null,
                 ),
                 child: Stack(
                   children: [
                      // Grid (Draggable)
                      Positioned(
                          top: provider.gridPosition * previewHeight,
                          left: 20, right: 20,
                          child: GestureDetector(
                              onVerticalDragUpdate: (details) {
                                  double newY = (provider.gridPosition * previewHeight) + details.delta.dy;
                                  // Clamp
                                  newY = newY.clamp(0.0, previewHeight - 50);
                                  // Update UI only, do not save to disk
                                  provider.setGridPosition(newY / previewHeight, save: false);
                              },
                              onVerticalDragEnd: (details) {
                                  // Persist on release
                                  provider.setGridPosition(provider.gridPosition, save: true);
                              },
                              child: Container(
                                  height: 200, 
                                  color: Colors.transparent, // Hit test
                                  child: CustomPaint(
                                      painter: GridPreviewPainter(),
                                  ),
                              ),
                          ),
                      ),
                      
                      // Pill (Draggable)
                      Positioned(
                          top: provider.pillPosition * previewHeight,
                          left: 20, right: 20,
                          child: GestureDetector(
                               onVerticalDragUpdate: (details) {
                                  double newY = (provider.pillPosition * previewHeight) + details.delta.dy;
                                  // Clamp
                                  newY = newY.clamp(0.0, previewHeight - 60);
                                  // Update UI only
                                  provider.setPillPosition(newY / previewHeight, save: false);
                              },
                              onVerticalDragEnd: (details) {
                                  // Persist
                                  provider.setPillPosition(provider.pillPosition, save: true);
                              },
                              child: Container(
                                  height: 60,
                                  decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(30),
                                      border: Border.all(color: Colors.white24),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Text(
                                      "Drag Me (Task Pill)", 
                                      style: TextStyle(color: Colors.white70),
                                  ),
                              ),
                          ),
                      ),
                   ],
                 ),
               ),
             ),
           ),
           
           // Bottom Controls
           Container(
               padding: const EdgeInsets.all(24),
               height: 220,
               color: Colors.grey[900],
               child: Column(
                   children: [
                       Row(
                           children: [
                               Expanded(
                                   child: TextField(
                                      controller: _ipController,
                                      style: const TextStyle(color: Colors.white),
                                      decoration: const InputDecoration(
                                          labelText: 'AuroraDesk Target IP (Optional)',
                                          labelStyle: TextStyle(color: Colors.white54),
                                          enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                                          focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white)),
                                      ),
                                      onChanged: (val) => provider.setEspIp(val),
                                   )
                               )
                           ],
                       ),
                       const SizedBox(height: 16),
                       Row(
                           children: [
                               Expanded(
                                   child: OutlinedButton.icon(
                                     onPressed: () => provider.pickBackgroundImage(),
                                     icon: const Icon(Icons.image),
                                     label: const Text("Change Background"),
                                   ),
                               ),
                               if (provider.backgroundImagePath != null)
                                   IconButton(
                                       onPressed: () => provider.clearBackgroundImage(),
                                       icon: const Icon(Icons.delete, color: Colors.redAccent),
                                   )
                           ],
                       ),
                   ],
               ),
           ),
        ],
      ),
    );
  }
}

class GridPreviewPainter extends CustomPainter {
    @override
    void paint(Canvas canvas, Size size) {
        final paint = Paint()..color = Colors.white24..style = PaintingStyle.fill;
        double r = 3;
        double gap = 15;
        // Draw a small grid representation
        for(int i=0; i<5; i++) {
            for(int j=0; j<15; j++) {
                canvas.drawCircle(Offset(j*gap + 10, i*gap + 10), r, paint);
            }
        }
    }
    @override
    bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
