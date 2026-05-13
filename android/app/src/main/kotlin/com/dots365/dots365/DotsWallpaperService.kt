package com.dots365.dots365

import android.app.WallpaperManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.SharedPreferences
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.os.Handler
import android.os.Looper
import android.service.wallpaper.WallpaperService
import android.view.MotionEvent
import android.view.SurfaceHolder
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class DotsWallpaperService : WallpaperService() {

    override fun onCreateEngine(): Engine {
        return DotsEngine()
    }

    inner class DotsEngine : Engine(), SharedPreferences.OnSharedPreferenceChangeListener {
        private val handler = Handler(Looper.getMainLooper())
        private val drawRunnable = Runnable { draw() }
        
        // Task Cycling
        private var currentTaskIndex = 0
        private val taskCycleRunnable = object : Runnable {
            override fun run() {
                synchronized(this@DotsEngine) {
                    if (taskList.isNotEmpty()) {
                        currentTaskIndex = (currentTaskIndex + 1) % taskList.size
                    }
                }
                draw()
                handler.postDelayed(this, 5000) // Cycle every 5 seconds
            }
        }
        
        private var visible = false

        // Data
        private var taskList: List<String> = emptyList()
        private var dotIntensities: Map<Int, Float> = emptyMap()
        
        // Customization
        private var pillPositionPct = 0.4f
        private var gridPositionPct = 0.6f
        private var backgroundImagePath: String? = null
        private var backgroundBitmap: android.graphics.Bitmap? = null
        private var isBitmapLoading = false

        // Paints
        private val bgPaint = Paint().apply { color = Color.BLACK }
        private val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { 
            style = Paint.Style.FILL
        }
        
        private val pillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { 
            color = Color.argb(40, 0, 0, 0) // Darker glass for better contrast on bg
            style = Paint.Style.FILL
        }
        private val pillStrokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(30, 255, 255, 255)
            style = Paint.Style.STROKE
            strokeWidth = 3f 
        }
        private val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = 0xFFF5F5F5.toInt()
            textSize = 50f
            typeface = Typeface.create("sans-serif", Typeface.NORMAL)
            textAlign = Paint.Align.CENTER
            setShadowLayer(4f, 0f, 0f, Color.BLACK) // Shadow for readability on images
        }

        private val prefs: SharedPreferences by lazy {
            getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        }
        
        private val updateReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                 android.util.Log.d("DotsWallpaper", "Broadcast Received")
                 if (visible) {
                     val pill = if (intent.hasExtra("pill_position")) intent.getFloatExtra("pill_position", 0.4f) else null
                     val grid = if (intent.hasExtra("grid_position")) intent.getFloatExtra("grid_position", 0.6f) else null
                     loadData(pill, grid)
                     draw()
                 }
            }
        }

        override fun onCreate(surfaceHolder: SurfaceHolder?) {
            super.onCreate(surfaceHolder)
            prefs.registerOnSharedPreferenceChangeListener(this)
            
            // Register update receiver
            val updateFilter = IntentFilter("com.dots365.dots365.UPDATE_WALLPAPER")
            registerReceiver(updateReceiver, updateFilter, Context.RECEIVER_NOT_EXPORTED)
            
            loadData()
        }

        override fun onDestroy() {
            super.onDestroy()
            prefs.unregisterOnSharedPreferenceChangeListener(this)
            unregisterReceiver(updateReceiver)
            handler.removeCallbacks(taskCycleRunnable)
        }

        override fun onVisibilityChanged(visible: Boolean) {
            this.visible = visible
            if (visible) {
                loadData()
                handler.post(drawRunnable)
                handler.post(taskCycleRunnable)
            } else {
                handler.removeCallbacks(drawRunnable)
                handler.removeCallbacks(taskCycleRunnable)
            }
        }

        override fun onSurfaceChanged(holder: SurfaceHolder?, format: Int, width: Int, height: Int) {
            super.onSurfaceChanged(holder, format, width, height)
            draw()
        }

        override fun onSharedPreferenceChanged(sharedPreferences: SharedPreferences?, key: String?) {
             android.util.Log.d("DotsWallpaper", "Pref changed: $key")
             if (key != null && key.startsWith("flutter.")) {
                 loadData()
                 if (visible) draw()
             }
        }
        
        private fun loadData(overridePill: Float? = null, overrideGrid: Float? = null) {
            android.util.Log.d("DotsWallpaper", "Loading Data...")
            
            // DIAGNOSTIC DUMP
            val allPrefs = prefs.all
            android.util.Log.d("DotsWallpaper", "--- PREFS DUMP ---")
            for ((k, v) in allPrefs) {
                android.util.Log.d("DotsWallpaper", "  $k : $v (${v?.javaClass?.simpleName})")
            }
            android.util.Log.d("DotsWallpaper", "--------------------")
            
            // Run locally to avoid holding lock while reading prefs
            val newTasks = mutableListOf<String>()
            val count = prefs.getLong("flutter.task_count", 0).toInt()
            for (i in 0 until count) {
                val t = prefs.getString("flutter.task_$i", null)
                if (t != null) newTasks.add(t)
            }
            
            var newPillPos = overridePill ?: safeGetFloat("flutter.pill_position", 0.4f)
            var newGridPos = overrideGrid ?: safeGetFloat("flutter.grid_position", 0.6f)
            
            // If we have overrides, save them to prefs to fix the persistence issue for NEXT run
            if (overridePill != null || overrideGrid != null) {
                // We rely on Flutter to save, but we can also use these values for this session
                android.util.Log.d("DotsWallpaper", "Using Overrides - Pill: $newPillPos, Grid: $newGridPos")
            }
            
            android.util.Log.d("DotsWallpaper", "Loaded Pos - Pill: $newPillPos, Grid: $newGridPos")
            
            val newBgPath = prefs.getString("flutter.background_image_path", null)
            
            // Intensities
            var newIntensities: Map<Int, Float> = emptyMap()
            val jsonStr = prefs.getString("flutter.dot_intensities", null)
            if (jsonStr != null) {
                try {
                    val json = org.json.JSONObject(jsonStr)
                    val map = mutableMapOf<Int, Float>()
                    val keys = json.keys()
                    while(keys.hasNext()) {
                        val k = keys.next()
                        map[k.toInt()] = json.getDouble(k).toFloat()
                    }
                    newIntensities = map
                } catch (e: Exception) { e.printStackTrace() }
            }
            
            var pathChanged = false
            synchronized(this) {
                taskList = newTasks
                // Reset index if out of bounds safely
                if (currentTaskIndex >= taskList.size) currentTaskIndex = 0
                
                pillPositionPct = newPillPos
                gridPositionPct = newGridPos
                dotIntensities = newIntensities
                
                if (newBgPath != backgroundImagePath) {
                    backgroundImagePath = newBgPath
                    pathChanged = true
                }
            }
            
            if (pathChanged) {
               if (newBgPath != null) {
                   loadBitmapAsync(newBgPath)
               } else {
                   synchronized(this) {
                       backgroundBitmap = null
                   }
                   draw()
               }
            }
        }
        
        private fun loadBitmapAsync(path: String) {
            if (isBitmapLoading) return 
            isBitmapLoading = true
            
            Thread {
                try {
                    val bitmap = decodeSampledBitmapFromFile(path, 1080, 1920)
                    synchronized(this) {
                        if (backgroundImagePath == path) {
                            backgroundBitmap = bitmap
                        }
                        isBitmapLoading = false
                    }
                    handler.post { draw() }
                } catch (e: Exception) {
                    e.printStackTrace()
                    synchronized(this) { isBitmapLoading = false }
                }
            }.start()
        }

        private fun draw() {
            val holder = surfaceHolder
            var canvas: Canvas? = null
            try {
                canvas = holder.lockCanvas()
                if (canvas != null) {
                    // Copy state for drawing to avoid holding lock during draw
                    var tasks: List<String>
                    var idx: Int
                    var pillPos: Float
                    var gridPos: Float
                    var bg: android.graphics.Bitmap?
                    var intensities: Map<Int, Float>
                    
                    synchronized(this) {
                        tasks = taskList
                        idx = currentTaskIndex
                        pillPos = pillPositionPct
                        gridPos = gridPositionPct
                        bg = backgroundBitmap
                        intensities = dotIntensities
                    }
                    
                    if (idx >= tasks.size) idx = 0
                    
                    drawFrameRefactored(canvas, tasks, idx, pillPos, gridPos, bg, intensities)
                }
            } catch (e: Exception) {
                e.printStackTrace()
            } finally {
                if (canvas != null) {
                    try {
                        holder.unlockCanvasAndPost(canvas)
                    } catch (e: Exception) {
                        e.printStackTrace()
                    }
                }
            }
        }
        
        private fun drawFrameRefactored(
            canvas: Canvas, 
            tasks: List<String>, 
            taskIdx: Int, 
            pillPos: Float, 
            gridPos: Float,
            bg: android.graphics.Bitmap?,
            intensities: Map<Int, Float>
        ) {
            val width = canvas.width.toFloat()
            val height = canvas.height.toFloat()
            
            // 1. Background
            if (bg != null) {
                val src = android.graphics.Rect(0, 0, bg.width, bg.height)
                val scale = Math.max(width / src.width(), height / src.height())
                val scaledWidth = src.width() * scale
                val scaledHeight = src.height() * scale
                val left = (width - scaledWidth) / 2
                val top = (height - scaledHeight) / 2
                val dst = RectF(left, top, left + scaledWidth, top + scaledHeight)
                canvas.drawBitmap(bg, null, dst, null)
                canvas.drawColor(Color.argb(100, 0, 0, 0))
            } else {
                canvas.drawColor(Color.BLACK)
            }
            
            // 2. Task Pill
            if (tasks.isNotEmpty() && taskIdx < tasks.size) {
                val task = tasks[taskIdx]
                val pillWidth = width * 0.85f
                val pillHeight = 140f
                val pillY = height * pillPos
                
                val rect = RectF(
                    (width - pillWidth) / 2,
                    pillY,
                    (width + pillWidth) / 2,
                    pillY + pillHeight
                )
                
                canvas.drawRoundRect(rect, pillHeight/2, pillHeight/2, pillPaint)
                canvas.drawRoundRect(rect, pillHeight/2, pillHeight/2, pillStrokePaint)
                
                val fontMetrics = textPaint.fontMetrics
                val textHeight = fontMetrics.descent - fontMetrics.ascent
                val ty = pillY + pillHeight/2 - fontMetrics.ascent - textHeight/2
                canvas.drawText(task, width/2, ty, textPaint)
            }
            
            // 3. Grid
            val cols = 15
            val margin = width * 0.1f
            val gridWidth = width - 2 * margin
            val cellSize = gridWidth / cols
            val dotRadius = cellSize * 0.2f
            val gridStartY = height * gridPos
            
            for (i in 0 until 365) {
                val col = i % cols
                val row = i / cols
                val cx = margin + col * cellSize + cellSize / 2
                val cy = gridStartY + row * cellSize + cellSize / 2
                
                val intensity = intensities[i]
                val alpha = if (intensity != null) {
                    (50 + (205 * intensity)).toInt()
                } else {
                    50
                }
                dotPaint.color = Color.argb(alpha.coerceIn(20, 255), 255, 255, 255)
                canvas.drawCircle(cx, cy, dotRadius, dotPaint)
            }
        }
        
        private fun decodeSampledBitmapFromFile(path: String, reqWidth: Int, reqHeight: Int): android.graphics.Bitmap? {
            try {
                // First decode with inJustDecodeBounds=true to check dimensions
                val options = android.graphics.BitmapFactory.Options()
                options.inJustDecodeBounds = true
                android.graphics.BitmapFactory.decodeFile(path, options)

                // Calculate inSampleSize
                options.inSampleSize = calculateInSampleSize(options, reqWidth, reqHeight)

                // Decode bitmap with inSampleSize set
                options.inJustDecodeBounds = false
                return android.graphics.BitmapFactory.decodeFile(path, options)
            } catch (e: Exception) {
                e.printStackTrace()
                return null
            }
        }

        private fun calculateInSampleSize(options: android.graphics.BitmapFactory.Options, reqWidth: Int, reqHeight: Int): Int {
            // Raw height and width of image
            val (height: Int, width: Int) = options.run { outHeight to outWidth }
            var inSampleSize = 1

            if (height > reqHeight || width > reqWidth) {
                val halfHeight: Int = height / 2
                val halfWidth: Int = width / 2

                // Calculate the largest inSampleSize value that is a power of 2 and keeps both
                // height and width larger than the requested height and width.
                while (halfHeight / inSampleSize >= reqHeight && halfWidth / inSampleSize >= reqWidth) {
                    inSampleSize *= 2
                }
            }
            return inSampleSize
        }
        private fun safeGetFloat(key: String, defValue: Float): Float {
            return try {
                prefs.getFloat(key, defValue)
            } catch (e: ClassCastException) {
                try {
                    prefs.getString(key, null)?.toFloatOrNull() ?: defValue
                } catch (e2: Exception) {
                    defValue
                }
            } catch (e: Exception) {
                defValue
            }
        }
    }
}
