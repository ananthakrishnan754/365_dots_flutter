import 'package:flutter/material.dart';

class DotsGrid extends StatelessWidget {
  final Set<int> completedIndices;

  const DotsGrid({super.key, required this.completedIndices});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(double.infinity, 400),
      painter: _DotsPainter(completedIndices),
    );
  }
}

class _DotsPainter extends CustomPainter {
  final Set<int> completedIndices;

  _DotsPainter(this.completedIndices);

  @override
  void paint(Canvas canvas, Size size) {
    final paintEmpty = Paint()
      ..color = const Color(0xFF1A1A1A)
      ..style = PaintingStyle.fill;
    
    final paintFull = Paint()
      ..color = const Color(0xFFEDEDED)
      ..style = PaintingStyle.fill;
      
    final int cols = 15;
    final double margin = size.width * 0.1;
    final double gridWidth = size.width - 2 * margin;
    final double cellSize = gridWidth / cols;
    final double dotRadius = cellSize * 0.2;
    
    // We want to center the grid content vertically if size.height is large
    // But here we just start drawing.
    
    for (int i = 0; i < 365; i++) {
        final int col = i % cols;
        final int row = i ~/ cols;
        
        final double cx = margin + col * cellSize + cellSize / 2;
        final double cy = row * cellSize + cellSize / 2;
        
        canvas.drawCircle(Offset(cx, cy), dotRadius, completedIndices.contains(i) ? paintFull : paintEmpty);
    }
  }

  @override
  bool shouldRepaint(covariant _DotsPainter oldDelegate) {
     return oldDelegate.completedIndices != completedIndices;
  }
}
