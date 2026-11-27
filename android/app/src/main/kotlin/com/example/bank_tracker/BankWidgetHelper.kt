package com.example.bank_tracker

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.widget.RemoteViews
import org.json.JSONObject

object BankWidgetHelper {
    const val PREFS_NAME = "xerse_bank_widget_prefs"
    const val ACTION_ADD_TRANSACTION = "add_transaction"
    const val EXTRA_WIDGET_ACTION = "widget_action"
    const val ACTION_CYCLE_PERIOD = "com.example.bank_tracker.ACTION_CYCLE_PERIOD"

    enum class LayoutType { SIZE_4X1, SIZE_4X2, SIZE_2X2 }

    private data class ModeData(
        val expense: String,
        val income: String,
        val net: String,
        val period: String,
        val pillLabel: String,
        val secondary: String
    )

    fun refreshAllWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val providers = listOf(
            BankWidgetProvider::class.java to LayoutType.SIZE_4X2,
            BankWidgetBarProvider::class.java to LayoutType.SIZE_4X1,
            BankWidgetSquareProvider::class.java to LayoutType.SIZE_2X2
        )
        for ((clazz, defaultType) in providers) {
            val ids = manager.getAppWidgetIds(ComponentName(context, clazz))
            for (id in ids) {
                updateAppWidget(context, manager, id, clazz, defaultType)
            }
        }
    }

    fun cyclePeriodMode(context: Context, appWidgetId: Int): String {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val current = prefs.getString("mode_$appWidgetId", "today") ?: "today"
        val next = when (current) {
            "today" -> "month"
            "month" -> "all"
            else -> "today"
        }
        prefs.edit().putString("mode_$appWidgetId", next).apply()
        return next
    }

    fun saveSummaryMap(context: Context, args: Map<*, *>) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().apply {
            val keys = listOf(
                "todayExpense", "todayIncome", "todayNet", "todayPeriod",
                "monthExpense", "monthIncome", "monthNet", "monthPeriod",
                "allExpense", "allIncome", "allNet", "allPeriod",
                "todayShort", "monthShort", "lastTx"
            )
            for (k in keys) {
                putString(k, args[k] as? String ?: "")
            }
            apply()
        }
    }

    private fun resolveLayoutType(
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        defaultType: LayoutType
    ): LayoutType {
        val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
        val minW = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val minH = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)

        if (minW <= 0 || minH <= 0) return defaultType
        return when {
            minH < 130 -> LayoutType.SIZE_4X1
            minW < 220 -> LayoutType.SIZE_2X2
            else -> LayoutType.SIZE_4X2
        }
    }

    fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        providerClass: Class<out AppWidgetProvider>,
        defaultType: LayoutType
    ) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val mode = prefs.getString("mode_$appWidgetId", "today") ?: "today"

        var dataMap: Map<String, String> = loadFromPrefs(prefs)
        if (dataMap["todayExpense"].isNullOrEmpty() && dataMap["monthExpense"].isNullOrEmpty()) {
            dataMap = loadFromFlutterFallback(context)
        }

        val modeData = when (mode) {
            "month" -> ModeData(
                expense = dataMap["monthExpense"]?.takeIf { it.isNotEmpty() } ?: "₹0",
                income = dataMap["monthIncome"]?.takeIf { it.isNotEmpty() } ?: "₹0",
                net = dataMap["monthNet"]?.takeIf { it.isNotEmpty() } ?: "₹0",
                period = dataMap["monthPeriod"]?.takeIf { it.isNotEmpty() } ?: "This Month",
                pillLabel = "Month ↻",
                secondary = dataMap["todayShort"]?.takeIf { it.isNotEmpty() } ?: "Today: ₹0"
            )
            "all" -> ModeData(
                expense = dataMap["allExpense"]?.takeIf { it.isNotEmpty() } ?: "₹0",
                income = dataMap["allIncome"]?.takeIf { it.isNotEmpty() } ?: "₹0",
                net = dataMap["allNet"]?.takeIf { it.isNotEmpty() } ?: "₹0",
                period = dataMap["allPeriod"]?.takeIf { it.isNotEmpty() } ?: "All Time",
                pillLabel = "All ↻",
                secondary = dataMap["todayShort"]?.takeIf { it.isNotEmpty() } ?: "Today: ₹0"
            )
            else -> ModeData(
                expense = dataMap["todayExpense"]?.takeIf { it.isNotEmpty() } ?: "₹0",
                income = dataMap["todayIncome"]?.takeIf { it.isNotEmpty() } ?: "₹0",
                net = dataMap["todayNet"]?.takeIf { it.isNotEmpty() } ?: "₹0",
                period = dataMap["todayPeriod"]?.takeIf { it.isNotEmpty() } ?: "Today",
                pillLabel = "Today ↻",
                secondary = dataMap["monthShort"]?.takeIf { it.isNotEmpty() } ?: "Month: ₹0"
            )
        }
        val (expense, income, net, period, modePillLabel, secondaryLabel) = modeData

        val lastTx = dataMap["lastTx"]?.takeIf { it.isNotEmpty() } ?: "Tap to open ledger"
        val layoutType = resolveLayoutType(appWidgetManager, appWidgetId, defaultType)

        val layoutRes = when (layoutType) {
            LayoutType.SIZE_4X1 -> R.layout.bank_widget_4x1
            LayoutType.SIZE_2X2 -> R.layout.bank_widget_2x2
            LayoutType.SIZE_4X2 -> R.layout.bank_widget_layout
        }

        val views = RemoteViews(context.packageName, layoutRes)

        views.setTextViewText(R.id.widget_mode_btn, modePillLabel)
        views.setTextViewText(R.id.widget_expense, expense)
        views.setTextViewText(R.id.widget_income, income)

        if (layoutType != LayoutType.SIZE_4X1) {
            views.setTextViewText(R.id.widget_net, net)
            val squareLabel = when (mode) {
                "month" -> "MONTH SPENT"
                "all" -> "OVERALL SPENT"
                else -> "TODAY SPENT"
            }
            views.setTextViewText(
                R.id.widget_period,
                if (layoutType == LayoutType.SIZE_2X2) squareLabel else period
            )
        }

        if (layoutType == LayoutType.SIZE_4X2) {
            views.setTextViewText(R.id.widget_secondary, secondaryLabel)
            views.setTextViewText(R.id.widget_last_tx, lastTx)
        }

        // 1. Open app on root tap
        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            context,
            appWidgetId * 10 + 1,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.widget_root, openPending)

        // 2. Deep-link to Add Entry modal on "+ Add" / "+" tap
        val addIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            data = Uri.parse("xersewidget://add/$appWidgetId")
            putExtra(EXTRA_WIDGET_ACTION, ACTION_ADD_TRANSACTION)
        }
        val addPending = PendingIntent.getActivity(
            context,
            appWidgetId * 10 + 2,
            addIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.widget_add_btn, addPending)

        // 3. Cycle Today -> Month -> All right on the widget!
        val cycleIntent = Intent(context, providerClass).apply {
            action = ACTION_CYCLE_PERIOD
            data = Uri.parse("xersewidget://cycle/$appWidgetId")
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
        }
        val cyclePending = PendingIntent.getBroadcast(
            context,
            appWidgetId * 10 + 3,
            cycleIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        views.setOnClickPendingIntent(R.id.widget_mode_btn, cyclePending)

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }

    private fun loadFromPrefs(prefs: android.content.SharedPreferences): Map<String, String> {
        val map = mutableMapOf<String, String>()
        for ((k, v) in prefs.all) {
            if (v is String) map[k] = v
        }
        return map
    }

    private fun loadFromFlutterFallback(context: Context): Map<String, String> {
        val map = mutableMapOf<String, String>()
        try {
            val flutterPrefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val jsonStr = flutterPrefs.getString("flutter.widget_summary_json", null)
            if (!jsonStr.isNullOrEmpty()) {
                val obj = JSONObject(jsonStr)
                val it = obj.keys()
                while (it.hasNext()) {
                    val key = it.next()
                    map[key] = obj.optString(key, "")
                }
            }
        } catch (_: Exception) {
        }
        return map
    }
}

open class BaseBankWidgetProvider(
    private val defaultType: BankWidgetHelper.LayoutType
) : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            BankWidgetHelper.updateAppWidget(
                context,
                appWidgetManager,
                appWidgetId,
                this::class.java,
                defaultType
            )
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        BankWidgetHelper.updateAppWidget(
            context,
            appWidgetManager,
            appWidgetId,
            this::class.java,
            defaultType
        )
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == BankWidgetHelper.ACTION_CYCLE_PERIOD) {
            val appWidgetId = intent.getIntExtra(
                AppWidgetManager.EXTRA_APPWIDGET_ID,
                AppWidgetManager.INVALID_APPWIDGET_ID
            )
            if (appWidgetId != AppWidgetManager.INVALID_APPWIDGET_ID) {
                BankWidgetHelper.cyclePeriodMode(context, appWidgetId)
                val manager = AppWidgetManager.getInstance(context)
                BankWidgetHelper.updateAppWidget(
                    context,
                    manager,
                    appWidgetId,
                    this::class.java,
                    defaultType
                )
            }
        }
    }
}
