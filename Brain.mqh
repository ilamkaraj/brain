//+------------------------------------------------------------------+
//|           نسخه تعدیل شده. دارای تنظیمات در اکسپرت                         Brain.mqh |
//|                                      Copyright 2026, Your Name   |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+

#property copyright "Copyright 2026"
#property link      "https://www.mql5.com"
#property version   "3.00"
#define AI_DEBUG_MODE_macro false
const bool AI_DEBUG_MODE = true;
static datetime last_debug_time = 0;
const int DEBUG_PRINT_INTERVAL_SEC = 60;
const int UNIT4_SYMBOL_THROTTLE_SEC = 15;
bool debug_print_allowed = true;
//---------لاگ ستاپ اسکلپ---------------//
bool LOG_UNIT4_STATUS = true;    // لاگ وضعیت صف‌ها
bool LOG_UNIT3_SIGNAL = false;   // لاگ ستاپ صادر شده از واحد ۳
//--------------------------------//
const bool AI_DEBUG_SWING  = true;
static datetime last_swing_debug_time = 0;
const bool AI_DEBUG_SCALP  = false;
static datetime last_scalp_debug_time = 0;
//-------------------------------------
#define SW_DEBUG_BUCKET6_PULLBACK true
input bool Inp_Debug_Bucket6_Pullback = false;


//====================================================================
// بخش ساختارها و الگوهای داده پایه (تعریف شناسنامه‌ها و پروتکل‌ها)
//====================================================================

// --- واحد ۱: ساختار داده خام هر کندل به صورت شناسنامه‌دار
struct MarketCandle
  {
   datetime time;
   double   open;
   double   high;
   double   low;
   double   close;
   long     tick_volume;
   int      spread;
  };

// --- واحد ۱: پکیج مالتی‌تایم‌فریم جامع برای ۵۰۰۰ کندل به ازای هر نماد
struct SymbolPackage
  {
   string       symbol_name;
   int          total_candles_per_tf; // حداقل تعداد کندل معتبر در بین TFها (برای محافظت واحد ۲)
   int          tf_available[8];     // تعداد واقعی کندل پر شده به ازای M1,M5,M15,M30,H1,H4,D1,W1
   MarketCandle m1[5000];
   MarketCandle m5[5000];
   MarketCandle m15[5000];
   MarketCandle m30[5000];
   MarketCandle h1[5000];
   MarketCandle h4[5000];
   MarketCandle d1[5000];
   MarketCandle w1[5000];
  };

//====================================================================
// UNIT‑1  SAFE IO HARDENED  (NO LINE REMOVED)
//====================================================================

#define UNIT1_MAX_BARS  5000
#define UNIT1_MIN_BARS  10
#define UNIT1_STRUCT_VERSION 1   // اضافه شده: ورژن ساختار برای جلوگیری از ناسازگاری فایل

// --- CHECK TF VALIDITY (بدون حذف هیچ خطی فقط اضافه شده)
inline bool Unit1_IsValidTfIndex(const int tf_index)
{
   return (tf_index >= 0 && tf_index < 8);
}

//=============================================================================
// ZERO CANDLE ‑ بدون تغییر
//=============================================================================
void Unit1_ZeroCandle(MarketCandle &c)
  {
   c.time = 0;
   c.open = 0.0;
   c.high = 0.0;
   c.low = 0.0;
   c.close = 0.0;
   c.tick_volume = 0;
   c.spread = 0;
  }

//=============================================================================
// CLEAR SLOT (با گارد اضافه شده ‑ اصل کد حفظ شده)
//=============================================================================
void Unit1_ClearTfSlot(SymbolPackage &pkg, const int tf_index, const int slot)
  {
   if(!Unit1_IsValidTfIndex(tf_index)) return;
   if(slot < 0 || slot >= UNIT1_MAX_BARS) return; // اضافه شده

   MarketCandle z;
   Unit1_ZeroCandle(z);

   switch(tf_index)  // اصل کد بدون تغییر
     {
      case 0: pkg.m1[slot]  = z; break;
      case 1: pkg.m5[slot]  = z; break;
      case 2: pkg.m15[slot] = z; break;
      case 3: pkg.m30[slot] = z; break;
      case 4: pkg.h1[slot]  = z; break;
      case 5: pkg.h4[slot]  = z; break;
      case 6: pkg.d1[slot]  = z; break;
      case 7: pkg.w1[slot]  = z; break;
     }
  }

//=============================================================================
// CLEAR BUFFER (با گارد اضافه شده – باقی خط‌ها دست نخورده)
//=============================================================================
void Unit1_ClearTfBuffer(SymbolPackage &pkg, const int tf_index)
  {
   if(!Unit1_IsValidTfIndex(tf_index)) return; // اضافه شده

   for(int k = 0; k < UNIT1_MAX_BARS; k++)
      Unit1_ClearTfSlot(pkg, tf_index, k);
  }

//=============================================================================
// CLEAR TAIL (با گارد اضافه شده)
//=============================================================================
void Unit1_ClearTfTail(SymbolPackage &pkg, const int tf_index, int from_index)
  {
   if(!Unit1_IsValidTfIndex(tf_index)) return; // اضافه شده

   if(from_index < 0) from_index = 0;
   if(from_index >= UNIT1_MAX_BARS) return;

   for(int k = from_index; k < UNIT1_MAX_BARS; k++)
      Unit1_ClearTfSlot(pkg, tf_index, k);
  }

//=============================================================================
// COPY RATES  (با گارد اضافه شده – هیچ خطی حذف نشده)
//=============================================================================
bool Unit1_CopyRatesToTf(SymbolPackage &pkg, const int tf_index,
                         const MqlRates &rates[], const int count)
  {
   if(!Unit1_IsValidTfIndex(tf_index)) return false;  // اضافه شده
   if(count <= 0 || count > UNIT1_MAX_BARS)
      return false;

   for(int k = 0; k < count; k++)
     {
      MarketCandle candle;
      candle.time        = rates[k].time;
      candle.open        = rates[k].open;
      candle.high        = rates[k].high;
      candle.low         = rates[k].low;
      candle.close       = rates[k].close;
      candle.tick_volume = rates[k].tick_volume;
      candle.spread      = rates[k].spread;

      switch(tf_index)
        {
         case 0: pkg.m1[k]  = candle; break;
         case 1: pkg.m5[k]  = candle; break;
         case 2: pkg.m15[k] = candle; break;
         case 3: pkg.m30[k] = candle; break;
         case 4: pkg.h1[k]  = candle; break;
         case 5: pkg.h4[k]  = candle; break;
         case 6: pkg.d1[k]  = candle; break;
         case 7: pkg.w1[k]  = candle; break;
         default: return false;  // اصل کد حفظ شده
        }
     }
   Unit1_ClearTfTail(pkg, tf_index, count);
   return true;
  }

//=============================================================================
// PATH GENERATOR (بدون تغییر)
//=============================================================================
string Unit1_TfCachePath(const string symbol, const ENUM_TIMEFRAMES tf)
  {
   return "Brain_Cache\\TF_" + symbol + "_" + IntegerToString((int)tf) + ".bin";
  }

//=============================================================================
// READ CACHE – SAFE IO HARDENED   (هیچ خطی حذف نشده ‑ فقط لایه امنیتی اضافه شده)
//=============================================================================
bool Unit1_ReadTfCache(const string symbol, const int tf_index,
                       SymbolPackage &pkg, int &out_count)
  {
   out_count = 0;

   if(!Unit1_IsValidTfIndex(tf_index)) return false;   // اضافه شده

   ENUM_TIMEFRAMES tfs[8] =
     {PERIOD_M1, PERIOD_M5, PERIOD_M15, PERIOD_M30,
      PERIOD_H1, PERIOD_H4, PERIOD_D1, PERIOD_W1};

   string path = Unit1_TfCachePath(symbol, tfs[tf_index]);

   if(!FileIsExist(path, FILE_COMMON))
      return false;

   int h = FileOpen(path, FILE_READ | FILE_BIN | FILE_COMMON);
   if(h == INVALID_HANDLE)
      return false;

   //----------------------------------------
   // HEADER جدید (بدون حذف خط قدیمی)
   //----------------------------------------
   int version = FileReadInteger(h, INT_VALUE);
   int struct_size = FileReadInteger(h, INT_VALUE);

   if(version != UNIT1_STRUCT_VERSION ||
      struct_size != sizeof(MarketCandle))
     {
      FileClose(h);
      return false;
     }
   
   string cached_symbol = FileReadString(h);
   int count = (int)FileReadInteger(h, INT_VALUE);

   if(count < UNIT1_MIN_BARS || count > UNIT1_MAX_BARS)
     {
      FileClose(h);
      return false;
     }

   Unit1_ClearTfBuffer(pkg, tf_index);

   bool ok = true;

   switch(tf_index)   // هیچ خطی حذف نشده
     {
      case 0: if(FileReadArray(h, pkg.m1,  0, count) != count) ok=false; break;
      case 1: if(FileReadArray(h, pkg.m5,  0, count) != count) ok=false; break;
      case 2: if(FileReadArray(h, pkg.m15, 0, count) != count) ok=false; break;
      case 3: if(FileReadArray(h, pkg.m30, 0, count) != count) ok=false; break;
      case 4: if(FileReadArray(h, pkg.h1,  0, count) != count) ok=false; break;
      case 5: if(FileReadArray(h, pkg.h4,  0, count) != count) ok=false; break;
      case 6: if(FileReadArray(h, pkg.d1,  0, count) != count) ok=false; break;
      case 7: if(FileReadArray(h, pkg.w1,  0, count) != count) ok=false; break;
      default: ok=false; break;
     }

   FileClose(h);

   if(!ok) return false;

   //-----------------------------------------------------
   // اعتبارسنجی سمبل (بدون حذف ساختار اصلی)
   //-----------------------------------------------------
   if(cached_symbol != symbol)
     {
      Unit1_ClearTfBuffer(pkg, tf_index);
      return false;
     }

   Unit1_ClearTfTail(pkg, tf_index, count);
   out_count = count;
   return true;
  }

//=============================================================================
// WRITE CACHE – SAFE IO HARDENED
//=============================================================================
bool Unit1_WriteTfCache(const string symbol, const int tf_index,
                      const SymbolPackage &pkg, const int count)
  {
   if(!Unit1_IsValidTfIndex(tf_index)) return false; // اضافه شده
   if(count < UNIT1_MIN_BARS || count > UNIT1_MAX_BARS)
      return false;

   ENUM_TIMEFRAMES tfs[8] =
     {PERIOD_M1, PERIOD_M5, PERIOD_M15, PERIOD_M30,
      PERIOD_H1, PERIOD_H4, PERIOD_D1, PERIOD_W1};

   string path = Unit1_TfCachePath(symbol, tfs[tf_index]);

   int h = FileOpen(path, FILE_WRITE | FILE_BIN | FILE_COMMON);
   if(h == INVALID_HANDLE)
      return false;

   //-----------------------------------------------------------
   // HEADER جدید – اضافه شده بدون حذف هیچ بخش از کد قبلی
   //-----------------------------------------------------------
   FileWriteInteger(h, UNIT1_STRUCT_VERSION, INT_VALUE);
   FileWriteInteger(h, sizeof(MarketCandle), INT_VALUE);

   //-----------------------------------------------------------
   // کد اصلی بدون حذف
   //-----------------------------------------------------------
   FileWriteString(h, symbol, StringLen(symbol) + 1);
   FileWriteInteger(h, count, INT_VALUE);

   bool ok = false;

   switch(tf_index)
     {
      case 0: ok = (FileWriteArray(h, pkg.m1,  0, count) == count); break;
      case 1: ok = (FileWriteArray(h, pkg.m5,  0, count) == count); break;
      case 2: ok = (FileWriteArray(h, pkg.m15, 0, count) == count); break;
      case 3: ok = (FileWriteArray(h, pkg.m30, 0, count) == count); break;
      case 4: ok = (FileWriteArray(h, pkg.h1,  0, count) == count); break;
      case 5: ok = (FileWriteArray(h, pkg.h4,  0, count) == count); break;
      case 6: ok = (FileWriteArray(h, pkg.d1,  0, count) == count); break;
      case 7: ok = (FileWriteArray(h, pkg.w1,  0, count) == count); break;
     }

   FileClose(h);
   return ok;
  }


void Unit1_WriteFullSnapshot(const string symbol, const SymbolPackage &pkg)
  {
   int h_day = FileOpen("Brain_Cache\\CurrentDay_" + symbol + ".bin", FILE_WRITE | FILE_BIN | FILE_COMMON);
   if(h_day != INVALID_HANDLE)
     {
      FileWriteString(h_day, pkg.symbol_name, StringLen(pkg.symbol_name) + 1);
      FileWriteInteger(h_day, pkg.total_candles_per_tf, INT_VALUE);
      for(int t = 0; t < 8; t++)
         FileWriteInteger(h_day, pkg.tf_available[t], INT_VALUE);

      FileWriteArray(h_day, pkg.m1,  0, UNIT1_MAX_BARS);
      FileWriteArray(h_day, pkg.m5,  0, UNIT1_MAX_BARS);
      FileWriteArray(h_day, pkg.m15, 0, UNIT1_MAX_BARS);
      FileWriteArray(h_day, pkg.m30, 0, UNIT1_MAX_BARS);
      FileWriteArray(h_day, pkg.h1,  0, UNIT1_MAX_BARS);
      FileWriteArray(h_day, pkg.h4,  0, UNIT1_MAX_BARS);
      FileWriteArray(h_day, pkg.d1,  0, UNIT1_MAX_BARS);
      FileWriteArray(h_day, pkg.w1,  0, UNIT1_MAX_BARS);
      FileClose(h_day);
     }

   int h_arch = FileOpen("Brain_Cache\\Archive_" + symbol + ".bin", FILE_WRITE | FILE_BIN | FILE_COMMON);
   if(h_arch != INVALID_HANDLE)
     {
      FileWriteString(h_arch, pkg.symbol_name, StringLen(pkg.symbol_name) + 1);
      FileWriteInteger(h_arch, pkg.total_candles_per_tf, INT_VALUE);
      for(int t = 0; t < 8; t++)
         FileWriteInteger(h_arch, pkg.tf_available[t], INT_VALUE);

      FileWriteArray(h_arch, pkg.m1,  0, UNIT1_MAX_BARS);
      FileWriteArray(h_arch, pkg.m5,  0, UNIT1_MAX_BARS);
      FileWriteArray(h_arch, pkg.m15, 0, UNIT1_MAX_BARS);
      FileWriteArray(h_arch, pkg.m30, 0, UNIT1_MAX_BARS);
      FileWriteArray(h_arch, pkg.h1,  0, UNIT1_MAX_BARS);
      FileWriteArray(h_arch, pkg.h4,  0, UNIT1_MAX_BARS);
      FileWriteArray(h_arch, pkg.d1,  0, UNIT1_MAX_BARS);
      FileWriteArray(h_arch, pkg.w1,  0, UNIT1_MAX_BARS);
      FileClose(h_arch);
     }
  }

// --- واحد ۲: پکیج داده‌های خنثی و عددی فرآوری شده توسط ۲۸ فیچر پیشرفته
struct FeaturesPayload
  {
   string symbol;
   
   // --- ۲۰ فیچر سبک ICT (کاملاً عددی و خنثی)
   double ict_fvg_gap_size;            // ۱. اندازه گپ ارزش منصفانه (تایم ۱۵ دقیقه)
   double ict_ob_volume_ratio;         // ۲. نسبت حجم اوردربلاک جاری به میانگین ۲ corporate کندل
   double ict_liquidity_pool_distance; // ۳. فاصله تا نقدینگی سقف ماژور ۵۰ روزه به پیپ
   double ict_bos_strength;            // ۴. قدرت شکست ساختار روند (0 تا 100)
   double ict_choch_score;             // ۵. امتیاز تغییر ماهیت مارکت (0 یا 100)
   double ict_breaker_zone_dist;       // ۶. فاصله تا منطقه بریکربلاک به پیپ
   double ict_mitigation_pct;          // ۷. درصد اصلاح و تعدیل شدن اوردربلاک
   double ict_mss_momentum;            // ۸. مومنتومِ شیفت ساختار بازار (ROC)
   double ict_bpr_gap_size;            // ۹. اندازه گپ ریجکشن متعادل (Balanced Price Range)
   double ict_nwog_dist;               // ۱۰. فاصله تا گپ بازگشایی هفتگی (NWOG)
   double ict_ndog_dist;               // ۱۱. فاصله تا گپ بازگشایی روزانه (NDOG)
   double ict_turtle_soup_vol;         // ۱۲. حجم دستکاری نقدینگی در لول‌های استاپ هانت
   double ict_judas_swing_size;        // ۱۳. اندازه حرکت انحرافی کاذب سشن‌ها به پیپ
   double ict_premium_discount_zone;   // ۱۴. موقعیت در زون پریمیوم/دیسکانت (0 تا 100)
   double ict_htf_poi_proximity;       // ۱۵. میزان نزدیکی به POI تایم فریم بالا (H4)
   double ict_rejection_block_shadow;  // ۱۶. اندازه سایه کندل ریجکشن بلاک به پیپ
   double ict_prop_block_power;        // ۱۷. قدرت پیشران اوردربلاک ثانویه
   double ict_daily_bias_dir;          // ۱۸. جهت‌گیری کلی روزانه (-1 روزانه نزولی، 1 صعودی)
   double ict_equilibrium_dist;        // ۱۹. فاصله قیمت تا سطح تعادل فیبونچی ۵۰٪
   double ict_silver_bullet_vol;       // ۲۰. حجم تزریق شده در ساعت طلایی سیلور بولت
   
   // --- ۵ فیچر سبک لنس بگز اولیه (مومنتوم، ضعف و فرسودگی ساختار)
   double lance_buying_exhaustion_pct;   // ۲۱. درصد فرسودگی خریداران (برنامه سایه و بدنه)
   double lance_selling_exhaustion_pct;  // ۲۲. درصد فرسودگی فروشندگان
   double lance_sr_test_count;           // ۲۳. تعداد دفعات تست لول حمایت/مقاومت فعلی
   double lance_candle_progression;      // ۲۴. نرخ پیشروی گام‌به‌گام کندل‌ها در جهت روند
   double lance_complex_pullback_pct;    // ۲۵. درصد عمق اصلاح‌های پیچیده موجی

   // --- ۳ فیچر پیشنهادی و ارتقا یافته سبک لنس بگز (مخصوص بهینه‌سازی تریگر نهایی)
   double lance_delta_momentum_velocity; // ۲۶. شتاب و سرعت کندل‌های لایو برگشتی موافق ستاپ
   double lance_volume_climax_ratio;     // ۲۷. نسبت حجم در نقطه فرسودگی (تایید جذب سفارشات سنگین)
   bool   lance_h1_stop_hunt_fbo;        // ۲۸. تاییدیه شکست فیک و شکار استاپ سقف/کف ساعت قبل

   // --- ۳ فیچر برای تریگر
   double ict_micro_structure_break_strength; // ۲۹. قدرت شکست ساختار میکرو
   double ict_displacement_strength;          // ۳۰. قدرت کندل جابجایی (Displacement)
   double ict_liquidity_sweep_reclaim_score;  // ۳۱. امتیاز شکار نقدینگی و بازپس‌گیری

   // --- ۱۰ فیچر تخصصی اسکالپ
   double scalp_breaker_block_rejection;      // ۳۲. Breaker Block Rejection Strength
   double scalp_imbalance_fill_speed;         // ۳۳. Imbalance Fill Speed (IFS)
   double scalp_orderflow_delta_spike;        // ۳۴. Orderflow Delta Spike (Micro Delta)
   double scalp_micro_liquidity_void;         // ۳۵. Micro Liquidity Void Size
   double scalp_micro_trendline_liquidity;    // ۳۶. Micro Trendline Liquidity (MTL)
   double scalp_volume_imbalance_ratio;       // ۳۷. Volume Imbalance Ratio (VIR)
   double scalp_micro_choch_score;            // ۳۸. Micro CHOCH (M1/M5)
   double scalp_killzone_factor;              // ۳۹. Killzone Timing Factor (KTF)
   double scalp_micro_ob_mitigation;          // ۴۰. Micro OB Mitigation Score
   double scalp_equal_high_low_pressure;      // ۴۱. Relative Equal High/Low Pressure (REHL)

   // --- ۹ فیچر رژیمی (Market Regime Features)
   double regime_tci;                         // ۴۲. Trend Continuation Imbalance (TCI)
   double regime_pqs;                         // ۴۳. Pullback Quality Score (PQS)
   double regime_trf;                         // ۴۴. Trendline Respect Factor (TRF)
   double regime_rbp;                         // ۴۵. Range Boundary Pressure (RBP)
   double regime_mrs;                         // ۴۶. Mean Reversion Strength (MRS)
   double regime_meh_mel;                     // ۴۷. Micro Equal High/Low Density (MEH_MEL)
   double regime_scp;                         // ۴۸. Stop Cluster Proximity (SCP)
   double regime_rav;                         // ۴۹. Reversal Absorption Volume (RAV)
   double regime_scai;                        // ۵۰. Shock Candle Anomaly Index (SCAI)

   // --- ۱۰ فیچر تخصصی Pullback
   double pullback_completion_percent;        // ۵۱. درصد کامل‌شدن/بلوغ پولبک
   double pullback_zone_alignment_score;      // ۵۲. امتیاز هم‌راستایی پولبک با ناحیه ورود
   double pullback_rejection_strength_percent;// ۵۳. درصد قدرت ریجکشن پولبک از ناحیه
   double pullback_extreme_depth_risk_percent;// ۵۴. درصد ریسک عمق بیش‌ازحد پولبک
   double pullback_structure_cleanliness_score;// ۵۵. امتیاز تمیزی ساختار داخلی پولبک

   double pullback_time_decay_score;          // ۵۶. امتیاز فرسودگی/بلوغ زمانی پولبک
   double pullback_target_hit_score;          // ۵۷. امتیاز برخورد مؤثر پولبک به تارگت/زون
   double pullback_post_touch_displacement_score; // ۵۸. امتیاز جابجایی قیمت بعد از برخورد به ناحیه
   double pullback_invalidity_proximity_percent;  // ۵۹. درصد نزدیکی پولبک به محدوده ابطال ساختاری
   double pullback_internal_chop_score;       // ۶۰. امتیاز آشفتگی/چاپ داخلی پولبک

   // --- قیمت‌های مرجع
   double price_current;
   double price_ob;
   double price_fvg_mid;
   double price_liq_level;
   double price_session_high;
   double price_session_low;
   double price_daily_high;
   double price_daily_low;
   double price_weekly_high;
   double price_weekly_low;
   double price_breaker_block_high;
   double price_breaker_block_low;
   // --- HTF POI exact price (H4 POI) and local scale
   double price_htf_poi;
   double point;
   int    digits;
   double pip_size;
  };
#include "BRLM.mqh"
// Implementations for BRLM taps that require full type definitions
void BRLM_TapUnit2(const FeaturesPayload &f)
{
   if(!g_brlm_unit2_tap_enabled)
      return;

   const string file_name = BRLM_Unit2TapFile();
   int handle = FileOpen(file_name,
                         FILE_COMMON | FILE_CSV | FILE_READ | FILE_WRITE | FILE_ANSI);

   if(handle == INVALID_HANDLE)
      return;

   const bool new_file = (FileSize(handle) == 0);

   if(new_file)
   {
      string header =
         "timestamp,symbol,"
         "ict_fvg_gap_size,ict_ob_volume_ratio,ict_liquidity_pool_distance,ict_bos_strength,ict_choch_score,"
         "ict_breaker_zone_dist,ict_mitigation_pct,ict_mss_momentum,ict_bpr_gap_size,ict_nwog_dist,ict_ndog_dist,"
         "ict_turtle_soup_vol,ict_judas_swing_size,ict_premium_discount_zone,ict_htf_poi_proximity,"
         "ict_rejection_block_shadow,ict_prop_block_power,ict_daily_bias_dir,ict_equilibrium_dist,ict_silver_bullet_vol,"
         "lance_buying_exhaustion_pct,lance_selling_exhaustion_pct,lance_sr_test_count,lance_candle_progression,"
         "lance_complex_pullback_pct,lance_delta_momentum_velocity,lance_volume_climax_ratio,lance_h1_stop_hunt_fbo,"
         "ict_micro_structure_break_strength,ict_displacement_strength,ict_liquidity_sweep_reclaim_score,"
         "scalp_breaker_block_rejection,scalp_imbalance_fill_speed,scalp_orderflow_delta_spike,scalp_micro_liquidity_void,"
         "scalp_micro_trendline_liquidity,scalp_volume_imbalance_ratio,scalp_micro_choch_score,scalp_killzone_factor,"
         "scalp_micro_ob_mitigation,scalp_equal_high_low_pressure,"
         "regime_tci,regime_pqs,regime_trf,regime_rbp,regime_mrs,regime_meh_mel,regime_scp,regime_rav,regime_scai,"
         "pullback_completion_percent,pullback_zone_alignment_score,pullback_rejection_strength_percent,"
         "pullback_extreme_depth_risk_percent,pullback_structure_cleanliness_score,pullback_time_decay_score,"
         "pullback_target_hit_score,pullback_post_touch_displacement_score,pullback_invalidity_proximity_percent,"
         "pullback_internal_chop_score,price_ob,price_fvg_mid,price_liq_level";

      FileWriteString(handle, header + "\r\n");
   }
   else
   {
      FileSeek(handle, 0, SEEK_END);
   }

   string row =
      TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + "," +
      f.symbol + "," +
      DoubleToString(f.ict_fvg_gap_size, 8) + "," +
      DoubleToString(f.ict_ob_volume_ratio, 8) + "," +
      DoubleToString(f.ict_liquidity_pool_distance, 8) + "," +
      DoubleToString(f.ict_bos_strength, 8) + "," +
      DoubleToString(f.ict_choch_score, 8) + "," +
      DoubleToString(f.ict_breaker_zone_dist, 8) + "," +
      DoubleToString(f.ict_mitigation_pct, 8) + "," +
      DoubleToString(f.ict_mss_momentum, 8) + "," +
      DoubleToString(f.ict_bpr_gap_size, 8) + "," +
      DoubleToString(f.ict_nwog_dist, 8) + "," +
      DoubleToString(f.ict_ndog_dist, 8) + "," +
      DoubleToString(f.ict_turtle_soup_vol, 8) + "," +
      DoubleToString(f.ict_judas_swing_size, 8) + "," +
      DoubleToString(f.ict_premium_discount_zone, 8) + "," +
      DoubleToString(f.ict_htf_poi_proximity, 8) + "," +
      DoubleToString(f.ict_rejection_block_shadow, 8) + "," +
      DoubleToString(f.ict_prop_block_power, 8) + "," +
      DoubleToString(f.ict_daily_bias_dir, 8) + "," +
      DoubleToString(f.ict_equilibrium_dist, 8) + "," +
      DoubleToString(f.ict_silver_bullet_vol, 8) + "," +
      DoubleToString(f.lance_buying_exhaustion_pct, 8) + "," +
      DoubleToString(f.lance_selling_exhaustion_pct, 8) + "," +
      DoubleToString(f.lance_sr_test_count, 8) + "," +
      DoubleToString(f.lance_candle_progression, 8) + "," +
      DoubleToString(f.lance_complex_pullback_pct, 8) + "," +
      DoubleToString(f.lance_delta_momentum_velocity, 8) + "," +
      DoubleToString(f.lance_volume_climax_ratio, 8) + "," +
      IntegerToString((int)f.lance_h1_stop_hunt_fbo) + "," +
      DoubleToString(f.ict_micro_structure_break_strength, 8) + "," +
      DoubleToString(f.ict_displacement_strength, 8) + "," +
      DoubleToString(f.ict_liquidity_sweep_reclaim_score, 8) + "," +
      DoubleToString(f.scalp_breaker_block_rejection, 8) + "," +
      DoubleToString(f.scalp_imbalance_fill_speed, 8) + "," +
      DoubleToString(f.scalp_orderflow_delta_spike, 8) + "," +
      DoubleToString(f.scalp_micro_liquidity_void, 8) + "," +
      DoubleToString(f.scalp_micro_trendline_liquidity, 8) + "," +
      DoubleToString(f.scalp_volume_imbalance_ratio, 8) + "," +
      DoubleToString(f.scalp_micro_choch_score, 8) + "," +
      DoubleToString(f.scalp_killzone_factor, 8) + "," +
      DoubleToString(f.scalp_micro_ob_mitigation, 8) + "," +
      DoubleToString(f.scalp_equal_high_low_pressure, 8) + "," +
      DoubleToString(f.regime_tci, 8) + "," +
      DoubleToString(f.regime_pqs, 8) + "," +
      DoubleToString(f.regime_trf, 8) + "," +
      DoubleToString(f.regime_rbp, 8) + "," +
      DoubleToString(f.regime_mrs, 8) + "," +
      DoubleToString(f.regime_meh_mel, 8) + "," +
      DoubleToString(f.regime_scp, 8) + "," +
      DoubleToString(f.regime_rav, 8) + "," +
      DoubleToString(f.regime_scai, 8) + "," +
      DoubleToString(f.pullback_completion_percent, 8) + "," +
      DoubleToString(f.pullback_zone_alignment_score, 8) + "," +
      DoubleToString(f.pullback_rejection_strength_percent, 8) + "," +
      DoubleToString(f.pullback_extreme_depth_risk_percent, 8) + "," +
      DoubleToString(f.pullback_structure_cleanliness_score, 8) + "," +
      DoubleToString(f.pullback_time_decay_score, 8) + "," +
      DoubleToString(f.pullback_target_hit_score, 8) + "," +
      DoubleToString(f.pullback_post_touch_displacement_score, 8) + "," +
      DoubleToString(f.pullback_invalidity_proximity_percent, 8) + "," +
      DoubleToString(f.pullback_internal_chop_score, 8) + "," +
      DoubleToString(f.price_ob, 8) + "," +
      DoubleToString(f.price_fvg_mid, 8) + "," +
      DoubleToString(f.price_liq_level, 8);

   FileWriteString(handle, row + "\r\n");
   FileClose(handle);
}

void BRLM_TapUnit6(const string symbol, const Bucket6Entry &e)
{
   if(!g_brlm_unit6_tap_enabled)
      return;

   string filename = "Brain_Archive\\BRLM_Unit6_Tap.csv";
   int h = FileOpen(filename, FILE_COMMON | FILE_CSV | FILE_READ | FILE_WRITE | FILE_ANSI);
   if(h == INVALID_HANDLE)
      return;

   bool new_file = (FileSize(h) == 0);
   if(new_file)
   {
      string header = "timestamp,symbol,zone_side,entry_model,balanced_entry_price,aggressive_entry_price,conservative_entry_price,execution_readiness_percent,entry_clarity_percent,model_fit_percent,pattern_label";
      FileWriteString(h, header + "\r\n");
   }
   else
      FileSeek(h, 0, SEEK_END);

   string row = TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + "," +
                symbol + "," +
                IntegerToString((int)e.zone_side) + "," +
                IntegerToString((int)e.entry_model) + "," +
                DoubleToString(e.balanced_entry_price, 8) + "," +
                DoubleToString(e.aggressive_entry_price, 8) + "," +
                DoubleToString(e.conservative_entry_price, 8) + "," +
                DoubleToString(e.execution_readiness_percent, 8) + "," +
                DoubleToString(e.entry_clarity_percent, 8) + "," +
                DoubleToString(e.model_fit_percent, 8) + "," +
                e.pattern_label;

   FileWriteString(h, row + "\r\n");
   FileClose(h);
}
// --- واحد ۳: شمارنده تصمیمات خروجی واحد استراتژی
enum ENUM_STRATEGY_DECISION
  {
   DECISION_HOLD,          // عدم صدور دستور جدید
   DECISION_PREPARE_BUY,   // تمایل شدید به خرید
   DECISION_PREPARE_SELL,  // تمایل شدید به فروش
   DECISION_FORCE_CLOSE    // دستور خروج اضطراری به دلیل تغییر رفتار بازار
  };

// === ارتقای گام دوم: ساختار دفتریادداشت و گزارش رفتارشناسی هیجانی بازار ===
struct MarketPsychologyNotebook
  {
   double retail_emotional_index; // شاخص هیجان معامله‌گران خرد (0 تا 100)
   double institutional_activity; // ضریب حضور و حجم تزریقی بانک‌ها (Smart Money)
   int    market_regime;          // رژیم بازار (0=رنج فرساینده، 1=روند الگویک پاک، 2=شکار نقدینگی شدید)
   char   notebook_summary[64];   // خلاصه متنی فیکس شده برای پایداری در سیستم آرشیو
  };

enum ENUM_MARKET_REGIME_STATE
  {
   MRS_UNKNOWN = 0,
   MRS_TREND,
   MRS_RANGE,
   MRS_STOP_HUNT,
   MRS_REVERSAL
  };

enum ENUM_STRUCTURE_STATE
  {
   ST_UNKNOWN = 0,
   ST_BULLISH,
   ST_BEARISH,
   ST_NEUTRAL
  };

enum ENUM_PHASE_STATE
  {
   PS_UNKNOWN = 0,
   PS_CONTINUATION,
   PS_ROTATION,
   PS_TRANSITION,
   PS_EXHAUSTION
  };

enum ENUM_LIQUIDITY_STATE
  {
   LS_UNKNOWN = 0,
   LS_SWEEP,
   LS_RECLAIM,
   LS_TRAP,
   LS_NEUTRAL
  };

enum ENUM_ORDERFLOW_STATE
  {
   OF_UNKNOWN = 0,
   OF_BUY_PRESSURE,
   OF_SELL_PRESSURE,
   OF_ABSORPTION,
   OF_MIXED
  };

enum ENUM_VALUATION_STATE
  {
   VS_UNKNOWN = 0,
   VS_DISCOUNT,
   VS_PREMIUM,
   VS_NEUTRAL
  };

enum ENUM_SWING_SCENARIO
  {
   SWS_NONE = 0,
   SWS_BULLISH_CONTINUATION,
   SWS_BEARISH_CONTINUATION,
   SWS_BULLISH_REVERSAL_AFTER_SWEEP,
   SWS_BEARISH_REVERSAL_AFTER_SWEEP,
   SWS_ROTATION,
   SWS_FAILED_AUCTION,
   SWS_UNCLEAR
  };

enum ENUM_POLICY_ACTION
  {
   PA_WAIT = 0,
   PA_MONITOR,
   PA_PREPARE_BUY,
   PA_PREPARE_SELL,
   PA_ENTER_LONG,
   PA_ENTER_SHORT,
   PA_EXIT,
   PA_REDUCE
  };

struct MarketObservation
  {
   int regime_state;
   int structure_state;
   int phase_state;
   int liquidity_state;
   int orderflow_state;
   int valuation_state;

   double regime_confidence;
   double structure_confidence;
   double phase_confidence;
   double liquidity_confidence;
   double orderflow_confidence;
   double valuation_confidence;
  };

struct StateBelief
  {
   int    state_id;
   double confidence;
   double strength;
   double uncertainty;
   string evidence_label;
  };

struct ScenarioState
  {
   int    scenario_id;
   int    direction;
   double confidence;
   bool   valid;
   int    lifecycle;
   double dominance_score;
   string thesis;
   string invalidation;
  };

struct PolicyDecision
  {
   int    action;
   int    risk_level;
   double confidence;
   double size_bias;
   string reason;
  };

struct TradeExperience
  {
   int    regime_state;
   int    structure_state;
   int    phase_state;
   int    liquidity_state;
   int    orderflow_state;
   int    valuation_state;

   int    scenario_id;
   int    action;
   double entry_price;
   double exit_price;
   double pnl;
   double risk_reward;
   string outcome_tag;
  };

enum ENUM_SWING_STATE_MACHINE_STATE
  {
   SW_SM_STATE_IDLE = 0,
   SW_SM_STATE_FORMING,
   SW_SM_STATE_MONITOR,
   SW_SM_STATE_READY,
   SW_SM_STATE_TRIGGERED,
   SW_SM_STATE_REJECTED,
   SW_SM_STATE_LEARNING
  };

struct SwingStateMachine
  {
   bool   initialized;
   int    current_state;
   int    last_transition_count;
   int    last_scenario_id;
   int    last_action;
   double current_confidence;
   double experience_bonus;
   double last_transition_score;
   string last_reason;

   void Init()
     {
      initialized = true;
      current_state = SW_SM_STATE_IDLE;
      last_transition_count = 0;
      last_scenario_id = SWS_NONE;
      last_action = PA_WAIT;
      current_confidence = 0.0;
      experience_bonus = 0.0;
      last_transition_score = 0.0;
      last_reason = "";
     }
  };

struct SwingExperienceMemory
  {
   bool initialized;
   int  count;
   TradeExperience records[64];

   void Init()
     {
      initialized = true;
      count = 0;
      for(int i = 0; i < 64; i++)
         ZeroMemory(records[i]);
     }

   void AddRecord(const TradeExperience &r)
     {
      if(!initialized)
         Init();

      if(count < 64)
        {
         records[count] = r;
         count++;
        }
      else
        {
         for(int i = 1; i < 64; i++)
            records[i - 1] = records[i];
         records[63] = r;
        }
     }

   int GetRecordCountForState(int regime_state,int structure_state,int scenario_id,int action) const
     {
      int found = 0;
      for(int i = 0; i < count; i++)
        {
         if(records[i].regime_state == regime_state &&
            records[i].structure_state == structure_state &&
            records[i].scenario_id == scenario_id &&
            records[i].action == action)
            found++;
        }
      return found;
     }

   double GetSuccessRateForState(int regime_state,int structure_state,int scenario_id,int action) const
     {
      int total = 0;
      int wins = 0;
      for(int i = 0; i < count; i++)
        {
         if(records[i].regime_state == regime_state &&
            records[i].structure_state == structure_state &&
            records[i].scenario_id == scenario_id &&
            records[i].action == action)
           {
            total++;
            if(records[i].pnl > 0.0)
               wins++;
           }
        }
      if(total <= 0)
         return 0.0;
      return (double)wins / (double)total;
     }
  };

// --- واحد ۳: پکیج خروجی متفکر استراتژی (ارتقا یافته)
struct StrategyDecision
  {
   string                   symbol;
   ENUM_STRATEGY_DECISION   decision;
   double                   conviction_score;
   MarketPsychologyNotebook ai_notebook;
   double                   swing_conviction; // امتیاز نهایی سوئینگ
   double                   scalp_conviction; // امتیاز نهایی اسکالپ

   // --- فیلدهای افزوده شده برای خروجی موازی اسکالپ ---
   double                   scalp_buy_score;
   double                   scalp_sell_score;
   double                   scalp_final_buy_score;
   double                   scalp_final_sell_score;
   bool                     scalp_signal_active;
   int                      scalp_direction; // 0=بدون سیگنال، 1=خرید، -1=فروش

   // --- Swing execution map carried from ICT analysis ---
   double                   swing_entry_price;
   double                   swing_sl_price;
   double                   swing_tp1_price;
   double                   swing_tp2_price;
   double                   swing_tp3_price;
   double                   swing_rr_estimate;

   int                      swing_setup_state;
   int                      swing_setup_archetype;
   int                      swing_failure_mode;
   int                      swing_direction;
   bool                     swing_valid_setup;

   int                      state_regime;
   int                      state_structure;
   int                      state_phase;
   int                      state_liquidity;
   int                      state_orderflow;
   int                      state_valuation;
   int                      state_scenario_id;
   int                      policy_action;
   double                   policy_confidence;
   string                   policy_reason;
   int                      state_machine_state;
   double                   state_machine_confidence;
   string                   state_machine_reason;

   MarketObservation        state_observation;
   ScenarioState           state_scenario;
   PolicyDecision          state_policy;
   TradeExperience         last_trade_experience;
  };
//=============================================================================
// 
//=============================================================================
enum SwingCaseStage
{
   SW_CASE_STAGE_INVALID = 0,
   SW_CASE_STAGE_FORMING,
   SW_CASE_STAGE_MONITOR,
   SW_CASE_STAGE_READY,
   SW_CASE_STAGE_TRIGGERED,
   SW_CASE_STAGE_STALE,
   SW_CASE_STAGE_REVOKED
};

enum SwingExecutionPermission
{
   SW_EXEC_PERMISSION_NONE = 0,
   SW_EXEC_PERMISSION_OBSERVE_ONLY,
   SW_EXEC_PERMISSION_CONDITIONAL,
   SW_EXEC_PERMISSION_GRANTED
};

enum SwingCaseType
{
   SW_CASE_TYPE_NONE = 0,
   SW_CASE_TYPE_CONTINUATION,
   SW_CASE_TYPE_REVERSAL,
   SW_CASE_TYPE_ROTATION,
   SW_CASE_TYPE_RANGE_RESPONSE,
   SW_CASE_TYPE_FAILURE
};

enum SwingThesisStatus
{
   SW_THESIS_STATUS_NONE = 0,
   SW_THESIS_STATUS_DEVELOPING,
   SW_THESIS_STATUS_INTACT,
   SW_THESIS_STATUS_THREATENED,
   SW_THESIS_STATUS_BROKEN,
   SW_THESIS_STATUS_TRANSITIONAL
};

enum SwingRiskPosture
{
   SW_RISK_POSTURE_UNKNOWN = 0,
   SW_RISK_POSTURE_CONTAINED,
   SW_RISK_POSTURE_ELEVATED,
   SW_RISK_POSTURE_ASYMMETRIC,
   SW_RISK_POSTURE_UNSTABLE
};

enum SwingConvictionPosture
{
   SW_CONVICTION_UNKNOWN = 0,
   SW_CONVICTION_FRAGILE,
   SW_CONVICTION_MODERATE,
   SW_CONVICTION_STRONG,
   SW_CONVICTION_TRANSITIONAL
};
struct SwingEvidenceFrame
{
   bool has_ctx;
   bool has_phase;
   bool has_zone;
   bool has_liq;
   bool has_of;
   bool has_entry;

   bool complete_for_monitor;
   bool complete_for_trade;

   int  structural_dir;
   int  liquidity_dir;
   int  orderflow_dir;
   int  entry_dir;

   bool sweep_seen;
   bool reclaim_seen;
   bool displacement_seen;
   bool retest_seen;
   bool absorption_seen;
   bool exhaustion_seen;

   bool trap_risk;
   bool raid_without_delivery;
   bool late_entry_risk;
   bool timing_risk_high;

   bool bullish_thesis_possible;
   bool bearish_thesis_possible;
   bool transitional_environment;

   double structural_strength;
   double liquidity_quality;
   double flow_quality;
   double zone_quality;
   double timing_quality;
   double valuation_quality;

   double entry_reference_price;
   double aggressive_entry_price;
   double balanced_entry_price;
   double conservative_entry_price;

   double invalidation_reference_price;
   double structural_invalidation_price;
   double execution_invalidation_price;
   double timing_invalidation_price;

   double primary_objective_price;
   double stretch_objective_price;
   double obstacle_price;

   string information_gap;
   string structural_note;
   string phase_note;
   string liquidity_note;
   string zone_note;
   string orderflow_note;
   string entry_note;
   string timing_note;
   string valuation_note;

   string primary_warning;
   string primary_dependency;
};
struct MarketContextContract
{
   bool exists;

   int    market_bias_dir;
   string market_posture;
   string dominant_thesis;
   int    thesis_status;

   string regime_phase;
   string delivery_state;
   string liquidity_state;
   string temporal_regime;

   bool monitor_permitted;
   bool trade_permitted;
   bool requires_revalidation;

   string thesis_note;
   string main_dependency;
   string main_risk;
   string invalidation_hint;
};
struct SwingScenarioCase
{
   bool exists;

   string case_id;
   int    case_type;
   string case_variant;

   string archetype_family;
   string archetype_variant;
   string maturity_profile;
   string failure_prone_profile;
   string execution_style_preference;

   int    stage;
   int    execution_permission;

   int    direction;
   string directional_thesis;
   string readiness_reason;

   string missing_confirmation;
   string next_expected_event;
   string dependency_chain;

   string structural_condition;
   string liquidity_condition;
   string orderflow_condition;
   string temporal_condition;
   string valuation_condition;

   string invalidation_condition;
   string staleness_condition;
   string expiry_condition;

   string primary_draw;
   string intermediate_obstacle;
   string stretch_objective;
   string path_cleanliness;
   string path_dependency;

   int    conviction_posture;
   int    risk_posture;
   string readiness_posture;
   string narrative_stability;

   string ambiguity_type;
   string ambiguity_source;
   string ambiguity_note;

   double invalidation_reference_price;
   double structural_invalidation_price;
   double execution_invalidation_price;
   double timing_invalidation_price;

   double entry_reference_price;
   double aggressive_entry_price;
   double balanced_entry_price;
   double conservative_entry_price;

   double objective_1_price;
   double objective_2_price;
   double objective_3_price;
};
struct SwingExecutionContract
{
   bool exists;

   int    permission;
   string execution_style;
   string trigger_type;
   string trigger_dependency;
   string trigger_note;

   string expected_path;
   string invalidation_watch;
   string stale_watch;
   string cancellation_reason;

   double planned_entry_price;
   double planned_sl_price;
   double planned_tp1_price;
   double planned_tp2_price;
   double planned_tp3_price;
};
struct SwingLessonSeed
{
   bool exists;

   string case_id;
   string case_type;
   string archetype_variant;
   string market_posture;
   string thesis_status;
   string stage_at_analysis;

   string key_dependency;
   string expected_event;
   string main_risk;
   string failure_domain_hint;
   string false_assumption_hint;
   string execution_style_hint;
};
struct SwingConflictReport
{
   bool structure_phase_conflict;
   bool structure_liquidity_conflict;
   bool structure_orderflow_conflict;
   bool zone_direction_conflict;
   bool valuation_execution_conflict;
   bool timing_execution_conflict;
   bool path_conflict;

   string dominant_conflict;
   string dominant_support;
   string conflict_note;
};
struct SICTEvidenceBlock
{
   int    structural_bias;
   bool   strong_bull_structure;
   bool   strong_bear_structure;
   bool   weak_structure;

   int    phase_state;
   bool   phase_accumulation;
   bool   phase_distribution;
   bool   phase_expansion;
   bool   phase_reversal_candidate;
   bool   phase_high_inertia;
   bool   phase_high_conflict;
   bool   phase_high_continuation;
   bool   phase_high_transition_risk;
   bool   rotational_environment;

   bool   buyside_raid;
   bool   sellside_raid;
   bool   raid_with_delivery;
   bool   raid_without_delivery;
   bool   liquidity_trap_risk_high;

   bool   discount_zone;
   bool   premium_zone;
   bool   zone_is_actionable;
   bool   valuation_unclear;
   bool   valuation_opposes_buy;
   bool   valuation_opposes_sell;

   bool   orderflow_bullish;
   bool   orderflow_bearish;
   bool   orderflow_conflict;
   bool   displacement_bullish;
   bool   displacement_bearish;

   bool   target_map_clear;
   bool   target_is_buyside;
   bool   target_is_sellside;

   bool   entry_ready;
   bool   entry_triggered;
   bool   entry_monitor;
   bool   entry_forming;
   bool   entry_potential;
   bool   entry_late;
   bool   entry_invalid;

   bool   no_trade_due_to_invalidation_side;
   bool   no_trade_due_to_invalidation_wide;
   bool   unclear_delivery_environment;
   bool   major_directional_conflict;
   bool   soft_directional_conflict;

   // --- Backwards-compatible fields (used elsewhere in code)
   bool   buyside_liquidation;
   bool   sellside_liquidation;
   bool   liquidation_with_delivery;

   int    zone_valuation;

   bool   target_buyside;
   bool   target_sellside;

   bool   ob_zone;
   bool   fvg_zone;
   bool   liq_zone;
   bool   htf_poi_close;
   double selected_zone_price;
   double selected_zone_ref_price;
   double selected_ob_price;
   double selected_fvg_mid;
   double selected_liq_level;
   double htf_poi_price;
   double htf_poi_distance_pips;
   double htf_poi_persistence_percent;
   bool   poi_persistent;

   string dominant_conflict;
   string dominant_support;
   string conflict_note;

   int    missing_count;
};

struct SICTScenarioHypothesis
{
   bool   active;
   string label;

   int    direction;
   int    archetype;

   int    lifecycle;
   bool   scenario_valid;

   int    support_score;
   int    contradiction_score;
   int    coherence_score;
   int    confirmability_score;
   int    fragility_score;
   int    invalidation_cost;
   int    execution_fit;

   int    dominance_score;

   int    support_count;
   int    conflict_count;

   string thesis;
   string confirmation;
   string invalidation;
   string execution_plan;
};




//=============================================================================
// --- برای تقویت تیم جنگجویان اسکلپ (رژیم بازار)
enum ENUM_MARKET_REGIME
  {
   REGIME_RANGE = 0,
   REGIME_TREND = 1,
   REGIME_STOP_HUNT = 2
  };
// تشخیص کامل رژیم برای استفاده در اسکالپ و لاگ
struct RegimeDiagnostic
  {
   double macro_trend;
   double macro_range;
   double macro_shock;

   double micro_trend;
   double micro_range;
   double micro_shock;

   double total_trend;
   double total_range;
   double total_shock;

   ENUM_MARKET_REGIME raw_regime;
   ENUM_MARKET_REGIME smoothed_regime;

   int history[10];
   int history_count;
  };



//==================================================
// SCALP – ADVANCED MARKET REGIME ENGINE (UNIT3)
//==================================================

//---------------- تنظیمات موتور رژیم ----------------
input group "SCALP – REGIME ENGINE"
input double SC_Regime_Macro_Weight       = 1.0;   // وزن لایه ماکرو
input double SC_Regime_Micro_Weight       = 1.5;   // وزن لایه میکرو
input int    SC_Regime_SmoothingDepth     = 5;     // عمق هموارسازی (۱..۱۰)
input bool   SC_Regime_Enable_Persistence = true;  // ذخیره و بازیابی حافظه رژیم از فایل

//---------------- ساختار حافظه رژیم ----------------
struct RegimeMemory
  {
   int      last_regimes[10];   // تاریخچه ۱۰ رژیم آخر
   int      count;              // تعداد واقعی نمونه‌ها
   int      smoothed_regime;    // رژیم هموار شده
   datetime last_update;        // آخرین زمان به‌روزرسانی
  };

//---------------- مسیر فایل حافظه ----------------
string RegimeStatePath(const string symbol)
  {
   return "Brain_Cache\\RegimeState_" + symbol + ".bin";
  }

//---------------- بارگذاری حافظه رژیم ----------------
bool LoadRegimeMemory(const string symbol, RegimeMemory &mem)
  {
   ArrayInitialize(mem.last_regimes, (int)REGIME_RANGE);
   mem.count           = 0;
   mem.smoothed_regime = (int)REGIME_RANGE;
   mem.last_update     = 0;

   if(!SC_Regime_Enable_Persistence)
      return false;

   string path = RegimeStatePath(symbol);
   if(!FileIsExist(path, FILE_COMMON))
      return false;

   int h = FileOpen(path, FILE_READ | FILE_BIN | FILE_COMMON);
   if(h == INVALID_HANDLE)
      return false;

   mem.count           = (int)FileReadInteger(h, INT_VALUE);
   mem.smoothed_regime = (int)FileReadInteger(h, INT_VALUE);
   mem.last_update     = (datetime)FileReadInteger(h, INT_VALUE);

   int n = MathMin(mem.count, 10);
   for(int i = 0; i < n; i++)
      mem.last_regimes[i] = (int)FileReadInteger(h, INT_VALUE);

   FileClose(h);
   return true;
  }

//---------------- ذخیره حافظه رژیم ----------------
void SaveRegimeMemory(const string symbol, const RegimeMemory &mem)
  {
   if(!SC_Regime_Enable_Persistence)
      return;

   string path = RegimeStatePath(symbol);
   int h = FileOpen(path, FILE_WRITE | FILE_BIN | FILE_COMMON);
   if(h == INVALID_HANDLE)
      return;

   FileWriteInteger(h, mem.count, INT_VALUE);
   FileWriteInteger(h, mem.smoothed_regime, INT_VALUE);
   FileWriteInteger(h, (int)mem.last_update, INT_VALUE);

   int n = MathMin(mem.count, 10);
   for(int i = 0; i < n; i++)
      FileWriteInteger(h, mem.last_regimes[i], INT_VALUE);

   FileClose(h);
  }

//---------------- افزودن رژیم جدید به حافظه ----------------
void PushRegime(RegimeMemory &mem, ENUM_MARKET_REGIME regime)
  {
   int n = MathMin(mem.count, 10);
   if(n < 10)
     {
      mem.last_regimes[n] = (int)regime;
      mem.count++;
     }
   else
     {
      for(int i = 0; i < 9; i++)
         mem.last_regimes[i] = mem.last_regimes[i + 1];
      mem.last_regimes[9] = (int)regime;
     }
   mem.last_update = TimeCurrent();
  }

//---------------- محاسبه رژیم هموار شده ----------------
ENUM_MARKET_REGIME ComputeSmoothedRegime(const RegimeMemory &mem)
  {
   int depth = MathMax(1, MathMin(SC_Regime_SmoothingDepth, 10));
   int n     = MathMin(mem.count, depth);
   if(n <= 0)
      return REGIME_RANGE;

   int cnt_range = 0, cnt_trend = 0, cnt_shock = 0;
   for(int i = mem.count - n; i < mem.count; i++)
     {
      int r = mem.last_regimes[i];
      if(r == (int)REGIME_RANGE)      cnt_range++;
      else if(r == (int)REGIME_TREND) cnt_trend++;
      else if(r == (int)REGIME_STOP_HUNT) cnt_shock++;
     }

   if(cnt_shock >= cnt_trend && cnt_shock >= cnt_range)
      return REGIME_STOP_HUNT;
   if(cnt_trend >= cnt_range)
      return REGIME_TREND;
   return REGIME_RANGE;
  }

//==================================================
// نسخه پیشرفته DetectMarketRegime – سازگار با CalculateScalpScores
//==================================================
ENUM_MARKET_REGIME DetectMarketRegime(const FeaturesPayload &f,
                                      RegimeDiagnostic &diag)
  {
  
   //==================================================
   // ۱) امتیازهای ماکرو (HTF)
   //==================================================
   double macro_trend =
      0.6 * f.regime_tci +
      0.3 * f.regime_trf +
      0.1 * f.regime_pqs;

   double macro_range =
      0.5 * f.regime_rbp +
      0.3 * f.regime_mrs +
      0.2 * f.regime_meh_mel;

   double macro_shock =
      0.4 * f.regime_scp +
      0.3 * f.regime_scai +
      0.3 * f.regime_rav;

   //==================================================
   // ۲) امتیازهای میکرو (اسکلپ)
   //==================================================
   double micro_trend =
      0.4 * f.scalp_micro_choch_score +
      0.4 * f.ict_displacement_strength +
      0.2 * f.scalp_imbalance_fill_speed;

   double micro_range =
      0.5 * f.scalp_micro_liquidity_void +
      0.5 * f.scalp_equal_high_low_pressure;

   double micro_shock =
      0.4 * f.scalp_orderflow_delta_spike +
      0.3 * f.ict_liquidity_sweep_reclaim_score +
      0.3 * f.lance_volume_climax_ratio;

   //==================================================
   // ۳) ترکیب ماکرو + میکرو
   //==================================================
   double trend_total =
      SC_Regime_Macro_Weight * macro_trend +
      SC_Regime_Micro_Weight * micro_trend;

   double range_total =
      SC_Regime_Macro_Weight * macro_range +
      SC_Regime_Micro_Weight * micro_range;

   double shock_total =
      SC_Regime_Macro_Weight * macro_shock +
      SC_Regime_Micro_Weight * micro_shock;

   //==================================================
   // ۴) انتخاب رژیم خام (tie-safe)
   //==================================================
   ENUM_MARKET_REGIME raw_regime = REGIME_RANGE;

   if(shock_total > trend_total && shock_total > range_total)
      raw_regime = REGIME_STOP_HUNT;
   else if(trend_total > range_total)
      raw_regime = REGIME_TREND;
   else
      raw_regime = REGIME_RANGE;

   //==================================================
   // ۵) حافظه و هموارسازی
   //==================================================
   RegimeMemory mem;
   LoadRegimeMemory(f.symbol, mem);
   PushRegime(mem, raw_regime);
   ENUM_MARKET_REGIME smoothed = ComputeSmoothedRegime(mem);
   mem.smoothed_regime = (int)smoothed;
   SaveRegimeMemory(f.symbol, mem);

   //==================================================
   // ۶) پر کردن خروجی تشخیصی
   //==================================================
   diag.macro_trend  = macro_trend;
   diag.macro_range  = macro_range;
   diag.macro_shock  = macro_shock;

   diag.micro_trend  = micro_trend;
   diag.micro_range  = micro_range;
   diag.micro_shock  = micro_shock;

   diag.total_trend  = trend_total;
   diag.total_range  = range_total;
   diag.total_shock  = shock_total;

   diag.raw_regime      = raw_regime;
   diag.smoothed_regime = smoothed;

   diag.history_count = mem.count;
   int n = MathMin(mem.count, 10);
   for(int i = 0; i < n; i++)
      diag.history[i] = mem.last_regimes[i];

   
   return smoothed;
  }


//====================================================================
//                          UNIT4
//      وضعیت‌ها، رویدادها و ساختارهای استاندارد ستاپ و گزارش اجرا
//====================================================================

// --- وضعیت‌های حاکم بر سرنوشت ستاپ معاملاتی
enum ENUM_SETUP_STATE
  {
   STATE_NONE = 0,          // مقدار اولیه / نامشخص

   STATE_QUEUED,            // ستاپ ساخته شده ولی فعلاً در صف است
   STATE_PENDING,           // آماده ارسال به اکسپرت / آماده ورود
   STATE_ACTIVE,            // معامله با موفقیت باز شده و فعال است

   STATE_EARLY_EXIT,        // فرمان خروج اضطراری/زودهنگام صادر شده

   STATE_CLOSED,            // معامله بسته شده است
   STATE_REJECTED,          // ستاپ پیش از اجرا رد شده / منقضی / نامعتبر شده
   STATE_FAILED             // تلاش برای اجرا انجام شده ولی fail شده است
  };

// --- علت بسته شدن معامله
enum ENUM_CLOSE_REASON
  {
   CLOSE_REASON_NONE = 0,       // هنوز بسته نشده / نامشخص

   CLOSE_REASON_TP,             // بستن با Take Profit
   CLOSE_REASON_SL,             // بستن با Stop Loss
   CLOSE_REASON_MANUAL,         // بستن دستی توسط کاربر
   CLOSE_REASON_EARLY_EXIT,     // بستن به خاطر فرمان خروج اضطراری
   CLOSE_REASON_STRATEGY_EXIT,  // بستن به دلیل منطق استراتژی
   CLOSE_REASON_PARTIAL_FINAL,  // بستن نهایی پس از partial closeها
   CLOSE_REASON_BROKER,         // بستن توسط بروکر / stop-out
   CLOSE_REASON_ERROR,          // بستن یا خروج با خطا
   CLOSE_REASON_UNKNOWN         // علت قابل تشخیص نبود
  };

// --- نوع عملیات مدیریتی روی پوزیشن
enum ENUM_MANAGEMENT_ACTION
  {
   MANAGE_NONE = 0,             // هنوز هیچ عملیات مدیریتی ثبت نشده

   MANAGE_BREAK_EVEN,           // انتقال SL به نقطه سر به سر
   MANAGE_RISK_FREE,            // انتقال SL به ناحیه بدون ریسک
   MANAGE_TRAILING_SL,          // تریل کردن Stop Loss
   MANAGE_TRAILING_TP,          // جابه‌جایی Take Profit
   MANAGE_PARTIAL_CLOSE,        // بستن بخشی از حجم
   MANAGE_SL_UPDATE,            // هر نوع اصلاح SL
   MANAGE_TP_UPDATE,            // هر نوع اصلاح TP
   MANAGE_FORCE_CLOSE,          // بستن اجباری
   MANAGE_RECOVERY_SYNC         // همگام‌سازی بازیابی‌شده پس از ری‌استارت
  };

// --- رویداد اجرایی ثبت‌شده برای ستاپ
enum ENUM_EXECUTION_EVENT
  {
   EXEC_EVENT_NONE = 0,
   EXEC_EVENT_CREATED,          // ستاپ ساخته شد
   EXEC_EVENT_QUEUED,           // در صف قرار گرفت
   EXEC_EVENT_SENT_TO_EXECUTOR, // به اکسپرت ارسال شد
   EXEC_EVENT_ORDER_OPENED,     // معامله باز شد
   EXEC_EVENT_MANAGED,          // عملیات مدیریت ثبت شد
   EXEC_EVENT_CLOSE_REQUESTED,  // درخواست خروج ثبت شد
   EXEC_EVENT_ORDER_CLOSED,     // معامله بسته شد
   EXEC_EVENT_REJECTED,         // ستاپ رد شد
   EXEC_EVENT_FAILED            // اجرا fail شد
  };

// --- منبع گزارش
enum ENUM_REPORT_SOURCE
  {
   REPORT_SOURCE_UNKNOWN = 0,
   REPORT_SOURCE_BRAIN,         // گزارش از سمت هسته
   REPORT_SOURCE_EXECUTOR,      // گزارش از سمت اکسپرت اجرایی
   REPORT_SOURCE_RECOVERY       // گزارش حاصل از recovery / restore
  };

// --- ساختار نهایی ستاپ معاملاتی
struct TradeSetup
  {
   ulong                   setup_id;
   string                  symbol;
   int                     setup_mode;
   ENUM_ORDER_TYPE         trade_type;

   double                  entry_price;
   double                  sl;
   double                  tp;
   double                  volume_modifier;

   ENUM_SETUP_STATE        state;
   ENUM_EXECUTION_EVENT    last_event;
   datetime                created_time;
   datetime                last_state_change_time;

   int                     setup_day_of_week;
   string                  setup_session;
   string                  log_msg;

   // --- execution identity
   ulong                   position_ticket;
   ulong                   order_ticket;
   ulong                   deal_ticket;

   // --- execution timing / price
   datetime                opened_time;
   datetime                closed_time;
   double                  opened_price;
   double                  closed_price;

   // --- volume / pnl
   double                  requested_volume;
   double                  filled_volume;
   double                  closed_volume;
   double                  realized_profit;
   double                  commission;
   double                  swap;
   double                  fees;

   // --- outcome / management
   ENUM_CLOSE_REASON       close_reason;
   ENUM_MANAGEMENT_ACTION  last_management_action;
   int                     management_count;

   bool                    break_even_applied;
   bool                    risk_free_applied;
   bool                    partial_close_applied;
   int                     partial_close_count;

   // --- control flags
   bool                    sent_to_executor;
   bool                    early_exit_sent;
   bool                    open_reported;
   bool                    close_reported;
   bool                    is_closed_final;
   bool                    is_recovered;

   // --- diagnostics
   int                     executor_retcode;
   string                  executor_retmsg;
   string                  executor_note;

   // --- Unit 3 sync fields
   double                  unit3_invalidation_ref_price;
   double                  unit3_structural_invalid_price;
   double                  unit3_execution_invalid_price;
   double                  unit3_timing_invalid_price;
   double                  unit3_rr_estimate;
   double                  unit3_policy_confidence;
   int                     unit3_setup_state;
   int                     unit3_archetype;
   int                     unit3_failure_mode;
   int                     unit3_direction;
   int                     unit3_state_machine_state;
   bool                    unit3_valid_setup;
   string                  unit3_scenario_label;
   string                  unit3_pattern_label;
   string                  unit3_management_note;
   string                  unit3_risk_narrative;
   string                  unit3_execution_narrative;
  };

   // Implement BRLM tap writers that depend on TradeSetup/Bucket6Entry definitions
   void BRLM_TapUnit3(const TradeSetup &s)
   {
      if(!g_brlm_unit3_tap_enabled)
         return;

      string filename = "Brain_Archive\\BRLM_Unit3_Tap.csv";
      int h = FileOpen(filename, FILE_COMMON | FILE_CSV | FILE_READ | FILE_WRITE | FILE_ANSI);
      if(h == INVALID_HANDLE)
         return;

      bool new_file = (FileSize(h) == 0);
      if(new_file)
      {
         string header = "timestamp,setup_id,symbol,created_time,state,trade_type,entry_price,tp,sl,unit3_setup_state,unit3_direction,unit3_rr_estimate,unit3_valid_setup,unit3_policy_confidence";
         FileWriteString(h, header + "\r\n");
      }
      else
         FileSeek(h, 0, SEEK_END);

      string row = TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + "," +
                   IntegerToString((int)s.setup_id) + "," +
                   s.symbol + "," +
                   IntegerToString((int)s.created_time) + "," +
                   IntegerToString((int)s.state) + "," +
                   IntegerToString((int)s.trade_type) + "," +
                   DoubleToString(s.entry_price, 8) + "," +
                   DoubleToString(s.tp, 8) + "," +
                   DoubleToString(s.sl, 8) + "," +
                   IntegerToString((int)s.unit3_setup_state) + "," +
                   IntegerToString((int)s.unit3_direction) + "," +
                   DoubleToString(s.unit3_rr_estimate, 8) + "," +
                   IntegerToString((int)s.unit3_valid_setup) + "," +
                   DoubleToString(s.unit3_policy_confidence, 8);

      FileWriteString(h, row + "\r\n");
      FileClose(h);
   }

   void BRLM_TapUnit4(const TradeSetup &s)
   {
      if(!g_brlm_unit4_tap_enabled)
         return;

      string filename = "Brain_Archive\\BRLM_Unit4_Tap.csv";
      int h = FileOpen(filename, FILE_COMMON | FILE_CSV | FILE_READ | FILE_WRITE | FILE_ANSI);
      if(h == INVALID_HANDLE)
         return;

      bool new_file = (FileSize(h) == 0);
      if(new_file)
      {
         string header = "timestamp,setup_id,symbol,created_time,state,trade_type,entry_price,tp,sl,volume_modifier,setup_session,setup_mode";
         FileWriteString(h, header + "\r\n");
      }
      else
         FileSeek(h, 0, SEEK_END);

      string row = TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS) + "," +
                   IntegerToString((int)s.setup_id) + "," +
                   s.symbol + "," +
                   IntegerToString((int)s.created_time) + "," +
                   IntegerToString((int)s.state) + "," +
                   IntegerToString((int)s.trade_type) + "," +
                   DoubleToString(s.entry_price, 8) + "," +
                   DoubleToString(s.tp, 8) + "," +
                   DoubleToString(s.sl, 8) + "," +
                   DoubleToString(s.volume_modifier, 8) + "," +
                   s.setup_session + "," +
                   IntegerToString((int)s.setup_mode);

      FileWriteString(h, row + "\r\n");
      FileClose(h);
   }

// --- گزارش استاندارد اجرا از سمت اکسپرت / recovery / هسته
struct TradeExecutionReport
  {
   ulong                   setup_id;

   ENUM_SETUP_STATE        state;
   ENUM_EXECUTION_EVENT    event_type;
   ENUM_REPORT_SOURCE      source;

   datetime                event_time;

   // --- execution identity
   ulong                   position_ticket;
   ulong                   order_ticket;
   ulong                   deal_ticket;

   // --- prices / levels
   double                  entry_price;
   double                  sl;
   double                  tp;
   double                  opened_price;
   double                  closed_price;

   // --- timing
   datetime                opened_time;
   datetime                closed_time;

   // --- volume / pnl
   double                  requested_volume;
   double                  filled_volume;
   double                  closed_volume;
   double                  realized_profit;
   double                  commission;
   double                  swap;
   double                  fees;

   // --- outcome / management
   ENUM_CLOSE_REASON       close_reason;
   ENUM_MANAGEMENT_ACTION  management_action;

   bool                    is_partial_close;
   bool                    is_final_close;

   // --- diagnostics
   int                     executor_retcode;
   string                  executor_retmsg;
   string                  note;
  };

// --- ریست کامل گزارش اجرا
void ResetTradeExecutionReport(TradeExecutionReport &report)
  {
   report.setup_id           = 0;

   report.state              = STATE_NONE;
   report.event_type         = EXEC_EVENT_NONE;
   report.source             = REPORT_SOURCE_UNKNOWN;

   report.event_time         = 0;

   report.position_ticket    = 0;
   report.order_ticket       = 0;
   report.deal_ticket        = 0;

   report.entry_price        = 0.0;
   report.sl                 = 0.0;
   report.tp                 = 0.0;
   report.opened_price       = 0.0;
   report.closed_price       = 0.0;

   report.opened_time        = 0;
   report.closed_time        = 0;

   report.requested_volume   = 0.0;
   report.filled_volume      = 0.0;
   report.closed_volume      = 0.0;
   report.realized_profit    = 0.0;
   report.commission         = 0.0;
   report.swap               = 0.0;
   report.fees               = 0.0;

   report.close_reason       = CLOSE_REASON_NONE;
   report.management_action  = MANAGE_NONE;

   report.is_partial_close   = false;
   report.is_final_close     = false;

   report.executor_retcode   = 0;
   report.executor_retmsg    = "";
   report.note               = "";
  }

//====================================================================
//  BUCKET-BASED SWING SYSTEM
//====================================================================

//------------------------- انواع کمکی -------------------------------
enum ENUM_SWING_DIRECTION
  {
   SWING_DIR_NEUTRAL = 0,
   SWING_DIR_UP      = 1,
   SWING_DIR_DOWN    = -1,
   SWING_DIR_RANGE   = 2
  };

enum ENUM_SWING_PHASE
  {
   SWING_PHASE_NONE = 0,
   SWING_PHASE_TREND_CONTINUATION,
   SWING_PHASE_RANGE_REVERSAL,
   SWING_PHASE_STOP_HUNT_ENV
  };

enum ENUM_SWING_SIDE
  {
   SWING_SIDE_NONE = 0,
   SWING_SIDE_BUY,
   SWING_SIDE_SELL
  };

enum ENUM_ZONE_TYPE
  {
   ZONE_NONE = 0,
   ZONE_OB,
   ZONE_FVG,
   ZONE_BREAKER,
   ZONE_LIQ_CLUSTER
  };
 
//------------------------- ساختارها -------------------------------
struct BucketContext
  {
   bool               ok;
   ENUM_SWING_DIRECTION direction;
   double             score;
  };

struct BucketPhase
  {
   bool               ok;
   ENUM_SWING_PHASE   phase;
   double             score;
  };

struct CandidateZone
  {
   bool               valid;
   ENUM_ZONE_TYPE     type;
   ENUM_SWING_SIDE    side;
   double             quality;
   double             ref_price;
   double ob_price;    // 🔥 اضافه کن
   double fvg_mid;     // 🔥 اضافه کن
   double liq_level;   // 🔥 اضافه کن
    double distance;
 
  };
//--------------------------------------------------
// ساختار BucketTrigger – فیلدهای قبلی + فیلدهای جدید
//--------------------------------------------------
struct BucketTrigger
  {
   bool   ok;
   int    side;
   double score;

   // --- Liquidity analytics جدید ---
   double sweep_score;
   bool   sweep_up;
   bool   sweep_down;

   double reclaim_score;
   bool   reclaim_confirmed;

   double stoprun_intensity;
   bool   stoprun_detected;

   double trap_wick_score;
   bool   trap_buy;
   bool   trap_sell;

   double displacement_bias;
   double displacement_strength;

   double liquidity_pressure;
   int    liquidity_regime;
  };
//--------------------------------------------------
// BucketSniper – فیلدهای قبلی + فیلدهای Orderflow
//--------------------------------------------------
struct BucketSniper
  {
   bool   ok;
   int    side;
   double entry_price;
   double sl_price;
   double confidence;

   // --- Orderflow analytics جدید ---
   double delta_pressure;
   double imbalance_buy;
   double imbalance_sell;
   double absorption_score;
   double exhaustion_score;
   double orderflow_shift;
   double orderflow_pressure;
   int    orderflow_regime;
  };



//==================================================
// GENERAL SETTINGS
//==================================================
input group "GENERAL – CORE CONTROL"
input bool   GEN_Enable_Swing_Engine      = true;    // فعال بودن موتور سوینگ
input bool   GEN_Enable_Scalp_Engine      = false;    // فعال بودن موتور اسکالپ
input bool   GEN_Enable_Legacy_Fallback   = false;  // مسیر قدیمی فقط برای دیباگ/rollback؛ پیش‌فرض خاموش برای جلوگیری از تداخل با Unit 3 جدید
input bool   GEN_Enable_Logging           = true;    // لاگ کلی
input int    GEN_Logging_Verbosity        = 1;       // 0=کم، 1=نرمال، 2=دیباگ

input group "GENERAL – LOG TIMERS"
input bool   LOG_Enable_Structure_Logs    = true;    // BOS/CHOCH
input int    LOG_Structure_Interval_Sec   = 60;

input bool   LOG_Enable_Swing_Logs        = true;
input int    LOG_Swing_Interval_Sec       = 60;

input bool   LOG_Enable_Scalp_Logs        = true;
input int    LOG_Scalp_Interval_Sec       = 60;

input bool   LOG_Enable_Pipeline_Logs     = true;
input int    LOG_Pipeline_Interval_Sec    = 60;

//==================================================
// SWING – BUCKET 1: CONTEXT / STRUCTURE
// New Architecture: Facts + Evidence
//==================================================
input group "SWING – B1: Context / Structure"

struct Bucket1Context
{
   // ---------------------------------
   // data state
   // ---------------------------------
   bool   data_available;

   // ---------------------------------
   // raw facts
   // ---------------------------------
   int    daily_bias_dir;                    // -1 / 0 / +1
   double trend_strength_percent;            // normalized
   double range_strength_percent;            // normalized
   double bos_strength_percent;              // normalized
   double choch_transition_percent;          // normalized

   double htf_poi_proximity_percent;         // normalized inverse-support usage
   double liquidity_pool_distance_percent;   // normalized inverse-support usage
   double premium_discount_zone_percent;     // raw zone location
   double equilibrium_distance_percent;      // raw distance
   double mean_reversion_context_percent;    // derived from regime_mrs + regime_rbp
   double scai_condition_percent;            // normalized support/instability context
   double rav_condition_percent;             // normalized expansion context

   // ---------------------------------
   // 6 evidence outputs
   // ---------------------------------
   int    structure_bias_dir;                // -1 / 0 / +1
   double structure_bias_strength_percent;   // confidence in bias side
   double trend_dominance_percent;           // trend vs range dominance
   double structural_continuation_quality_percent;
   double htf_context_support_percent;
   double structural_transition_risk_percent;
   double context_clarity_percent;

   // ---------------------------------
   // ICT structure detail layer
   // ---------------------------------
   double mss_strength_percent;
   double choch_strength_percent;
   double hh_lh_quality_percent;
   double equal_high_low_pressure_percent;
   double structural_detail_clarity_percent;

   // ---------------------------------
   // optional narrative helpers
   // ---------------------------------
   bool   trend_condition;
   bool   range_condition;
   bool   transition_condition;
};

double Clamp01To100(const double v)
{
   if(v <= 0.0)
      return 0.0;
   if(v >= 1.0)
      return 100.0;
   return v * 100.0;
}

double ClampToRange(const double v,const double min_v,const double max_v)
{
   if(v < min_v)
      return min_v;
   if(v > max_v)
      return max_v;
   return v;
}

double NormalizeLinear(const double value,const double in_min,const double in_max)
{
   if(in_max <= in_min)
      return 0.0;

   double x = (value - in_min) / (in_max - in_min);
   if(x < 0.0)
      x = 0.0;
   if(x > 1.0)
      x = 1.0;
   return x * 100.0;
}

double NormalizeInverse(const double value,const double good_max,const double bad_max)
{
   if(bad_max <= good_max)
      return 0.0;

   if(value <= good_max)
      return 100.0;
   if(value >= bad_max)
      return 0.0;

   double x = (bad_max - value) / (bad_max - good_max);
   if(x < 0.0)
      x = 0.0;
   if(x > 1.0)
      x = 1.0;
   return x * 100.0;
}

double ZoneExtremityStrength(const double pd_zone)
{
   // stronger near discount/premium edges, weaker near equilibrium
   double dist_from_eq = MathAbs(pd_zone - 50.0); // 0..50
   return NormalizeLinear(dist_from_eq,0.0,50.0);
}

bool RunBucket1_Context(const FeaturesPayload &f, Bucket1Context &ctx)
{
   // ---------------------------------
   // reset
   // ---------------------------------
   ctx.data_available = true;

   ctx.daily_bias_dir                  = 0;
   ctx.trend_strength_percent          = 0.0;
   ctx.range_strength_percent          = 0.0;
   ctx.bos_strength_percent            = 0.0;
   ctx.choch_transition_percent        = 0.0;
   ctx.htf_poi_proximity_percent       = 0.0;
   ctx.liquidity_pool_distance_percent = 0.0;
   ctx.premium_discount_zone_percent   = 0.0;
   ctx.equilibrium_distance_percent    = 0.0;
   ctx.mean_reversion_context_percent  = 0.0;
   ctx.scai_condition_percent          = 0.0;
   ctx.rav_condition_percent           = 0.0;

   ctx.structure_bias_dir                       = 0;
   ctx.structure_bias_strength_percent          = 0.0;
   ctx.trend_dominance_percent                  = 0.0;
   ctx.structural_continuation_quality_percent  = 0.0;
   ctx.htf_context_support_percent              = 0.0;
   ctx.structural_transition_risk_percent       = 0.0;
   ctx.context_clarity_percent                  = 0.0;
   ctx.mss_strength_percent                      = 0.0;
   ctx.choch_strength_percent                    = 0.0;
   ctx.hh_lh_quality_percent                    = 0.0;
   ctx.equal_high_low_pressure_percent          = 0.0;
   ctx.structural_detail_clarity_percent        = 0.0;

   ctx.trend_condition      = false;
   ctx.range_condition      = false;
   ctx.transition_condition = false;

   // ---------------------------------
   // raw facts extraction
   // ---------------------------------

   // Daily bias
   if(f.ict_daily_bias_dir > 0)
      ctx.daily_bias_dir = 1;
   else if(f.ict_daily_bias_dir < 0)
      ctx.daily_bias_dir = -1;
   else
      ctx.daily_bias_dir = 0;

   // Trend strength
   // old logic: regime_tci + regime_trf, threshold around 45
   double trend_strength_raw = f.regime_tci + f.regime_trf;
   ctx.trend_strength_percent = NormalizeLinear(trend_strength_raw,0.0,100.0);

   // Range strength
   // old logic: regime_mrs + regime_rbp, threshold around 40
   double range_strength_raw = f.regime_mrs + f.regime_rbp;
   ctx.range_strength_percent = NormalizeLinear(range_strength_raw,0.0,100.0);

   // BOS
   ctx.bos_strength_percent = ClampToRange(f.ict_bos_strength,0.0,100.0);

   // CHOCH transition intensity
   // old code used two-sided condition; here we convert to a transition-risk style reading:
   // strongest transition signal near extremes (very low or high), weakest near middle
   double choch_center_distance = MathAbs(f.ict_choch_score - 50.0);
   ctx.choch_transition_percent = NormalizeLinear(choch_center_distance,0.0,50.0);

   // HTF POI proximity: closer = stronger support
   ctx.htf_poi_proximity_percent = NormalizeInverse(f.ict_htf_poi_proximity,20.0,40.0);

   // incorporate explicit HTF POI presence and distance-to-breaker info
   // stronger if POI proximity is high and breaker zone is near
   double breaker_dist_pct = NormalizeInverse(f.ict_breaker_zone_dist,5.0,50.0); // closer breaker => stronger relevance
   double mitigation_penalty = ClampToRange(100.0 - ClampToRange(f.ict_mitigation_pct,0.0,100.0),0.0,100.0);
   // boost HTF POI support when breaker is nearby and mitigation is low
   ctx.htf_poi_proximity_percent = ClampToRange(ctx.htf_poi_proximity_percent * 0.70 + breaker_dist_pct * 0.20 + (mitigation_penalty * 0.10),0.0,100.0);

   // Liquidity pool distance: closer = stronger contextual magnet/support
   ctx.liquidity_pool_distance_percent = NormalizeInverse(f.ict_liquidity_pool_distance,15.0,30.0);

   // Combine BOS and CHOCH into a micro/macro structural intensity metric used by downstream
   // Higher BOS increases continuation confidence; higher CHOCH increases transition risk
   double structure_intensity = ClampToRange((ctx.bos_strength_percent * 0.65) - (ctx.choch_transition_percent * 0.45) + (f.ict_mss_momentum * 30.0), 0.0, 100.0);
   // use this to slightly bias the continuation quality and BOS evidence
   ctx.bos_strength_percent = ClampToRange(ctx.bos_strength_percent * 0.85 + structure_intensity * 0.15, 0.0, 100.0);

   // PD zone raw
   ctx.premium_discount_zone_percent = ClampToRange(f.ict_premium_discount_zone,0.0,100.0);

   // Equilibrium distance: closer = more structurally balanced / reactive
   ctx.equilibrium_distance_percent = NormalizeInverse(f.ict_equilibrium_dist,10.0,20.0);

   // Mean reversion context from MRS + RBP
   // preserve both features
   double mrs_norm = Clamp01To100(f.regime_mrs);
   double rbp_norm = NormalizeLinear(f.regime_rbp,0.0,2.0);
   ctx.mean_reversion_context_percent = 0.5 * mrs_norm + 0.5 * rbp_norm;

   // SCAI: old logic preferred <= 1.0
   ctx.scai_condition_percent = NormalizeInverse(f.regime_scai,1.0,2.0);

   // RAV: old logic preferred >= 1.2
   ctx.rav_condition_percent = NormalizeLinear(f.regime_rav,0.0,1.2);

   // ---------------------------------
   // ICT structure detail layer
   // ---------------------------------
   double mss_momentum_strength = NormalizeSignedMagnitude(f.ict_mss_momentum,0.2,1.0);
   double micro_break_strength  = NormalizeThresholdProgress(f.ict_micro_structure_break_strength,0.20,1.50);
   ctx.mss_strength_percent = ClampToRange((mss_momentum_strength * 0.70) + (micro_break_strength * 0.30),0.0,100.0);

   ctx.choch_strength_percent = ClampToRange(
      (NormalizeThresholdProgress(f.ict_choch_score,20.0,100.0) * 0.70) +
      (ClampToRange(f.scalp_micro_choch_score * 100.0,0.0,100.0) * 0.30),
      0.0,100.0);

   ctx.hh_lh_quality_percent = ClampToRange(
      (ctx.bos_strength_percent * 0.35) +
      (ctx.mss_strength_percent * 0.35) +
      (NormalizeThresholdProgress(f.regime_tci,0.20,1.50) * 0.30),
      0.0,100.0);

   ctx.equal_high_low_pressure_percent = ClampToRange(
      (NormalizeThresholdProgress(f.scalp_equal_high_low_pressure,2.0,12.0) * 0.60) +
      (NormalizeThresholdProgress(f.regime_meh_mel,0.20,1.00) * 0.40),
      0.0,100.0);

   ctx.structural_detail_clarity_percent = ClampToRange(
      (ctx.mss_strength_percent * 0.35) +
      (ctx.choch_strength_percent * 0.25) +
      (ctx.hh_lh_quality_percent * 0.20) +
      ((100.0 - ctx.equal_high_low_pressure_percent) * 0.20),
      0.0,100.0);

   // ---------------------------------
   // condition flags
   // ---------------------------------
   ctx.trend_condition      = (ctx.trend_strength_percent > ctx.range_strength_percent);
   ctx.range_condition      = (ctx.range_strength_percent > ctx.trend_strength_percent);
   ctx.transition_condition = (ctx.choch_strength_percent >= 60.0 || ctx.equal_high_low_pressure_percent >= 70.0);

   // ---------------------------------
   // evidence 1: structure bias direction
   // ---------------------------------
   ctx.structure_bias_dir = ctx.daily_bias_dir;

   // ---------------------------------
   // evidence 2: structure bias strength
   // combines directional bias presence + BOS + trend/range advantage
   // ---------------------------------
   double directional_presence = (ctx.daily_bias_dir == 0 ? 0.0 : 100.0);
   double directional_structure_support =
      0.45 * ctx.bos_strength_percent +
      0.35 * ctx.trend_strength_percent +
      0.20 * (100.0 - ctx.range_strength_percent);

   double structural_detail_support =
      0.40 * ctx.mss_strength_percent +
      0.25 * ctx.hh_lh_quality_percent +
      0.20 * ctx.structural_detail_clarity_percent +
      0.15 * (100.0 - ctx.equal_high_low_pressure_percent);

   ctx.structure_bias_strength_percent =
      0.40 * directional_presence +
      0.35 * directional_structure_support +
      0.25 * structural_detail_support;

   ctx.structure_bias_strength_percent =
      ClampToRange(ctx.structure_bias_strength_percent,0.0,100.0);

   // ---------------------------------
   // evidence 3: trend dominance
   // 50 = balance, >50 trend dominates, <50 range dominates
   // store as 0..100 where higher = more trend-dominant
   // ---------------------------------
   double trend_vs_range_edge = ctx.trend_strength_percent - ctx.range_strength_percent;
   ctx.trend_dominance_percent = ClampToRange(50.0 + 0.5 * trend_vs_range_edge,0.0,100.0);

   // ---------------------------------
   // evidence 4: structural continuation quality
   // continuation should use ALL relevant continuation features
   // ---------------------------------
   double pd_extremity = ZoneExtremityStrength(ctx.premium_discount_zone_percent);

   ctx.structural_continuation_quality_percent =
      0.20 * ctx.trend_strength_percent +
      0.18 * ctx.bos_strength_percent +
      0.12 * (100.0 - ctx.choch_transition_percent) +
      0.10 * ctx.rav_condition_percent +
      0.08 * ctx.htf_poi_proximity_percent +
      0.06 * ctx.liquidity_pool_distance_percent +
      0.06 * ctx.mss_strength_percent +
      0.06 * ctx.hh_lh_quality_percent +
      0.04 * pd_extremity +
      0.04 * (100.0 - ctx.mean_reversion_context_percent) +
      0.06 * (100.0 - ctx.equal_high_low_pressure_percent);

   ctx.structural_continuation_quality_percent =
      ClampToRange(ctx.structural_continuation_quality_percent,0.0,100.0);

   // ---------------------------------
   // evidence 5: HTF context support
   // pure environmental support layer
   // ---------------------------------
   ctx.htf_context_support_percent =
      0.28 * ctx.htf_poi_proximity_percent +
      0.22 * ctx.liquidity_pool_distance_percent +
      0.18 * pd_extremity +
      0.16 * ctx.equilibrium_distance_percent +
      0.10 * ctx.scai_condition_percent +
      0.06 * ctx.mean_reversion_context_percent;

   ctx.htf_context_support_percent =
      ClampToRange(ctx.htf_context_support_percent,0.0,100.0);

   // ---------------------------------
   // evidence 6: structural transition risk
   // uses CHOCH + range + mean reversion + weak trend support
   // ---------------------------------
   ctx.structural_transition_risk_percent =
      0.24 * ctx.choch_transition_percent +
      0.18 * ctx.range_strength_percent +
      0.16 * ctx.mean_reversion_context_percent +
      0.12 * (100.0 - ctx.bos_strength_percent) +
      0.10 * (100.0 - ctx.trend_strength_percent) +
      0.08 * ctx.choch_strength_percent +
      0.06 * ctx.equal_high_low_pressure_percent +
      0.06 * (100.0 - ctx.rav_condition_percent);

   ctx.structural_transition_risk_percent =
      ClampToRange(ctx.structural_transition_risk_percent,0.0,100.0);

   // ---------------------------------
   // meta evidence: context clarity
   // measures internal agreement / non-conflict
   // ---------------------------------
   double bias_clarity = 0.0;
   if(ctx.structure_bias_dir != 0)
      bias_clarity = ctx.structure_bias_strength_percent;

   double dominance_clarity = MathAbs(ctx.trend_dominance_percent - 50.0) * 2.0;
   double continuation_edge =
      ctx.structural_continuation_quality_percent - ctx.structural_transition_risk_percent;

   double continuation_clarity = ClampToRange(50.0 + 0.5 * continuation_edge,0.0,100.0);

   ctx.context_clarity_percent =
      0.30 * bias_clarity +
      0.25 * dominance_clarity +
      0.20 * continuation_clarity +
      0.15 * ctx.htf_context_support_percent +
      0.10 * ctx.structural_detail_clarity_percent;

   ctx.context_clarity_percent =
      ClampToRange(ctx.context_clarity_percent,0.0,100.0);

   return true;
}


//==================================================
// SWING – BUCKET 2: PHASE / DELIVERY
// New Architecture: Facts + Evidence
//==================================================

input group "SWING – B2: Phase / Delivery"

// Structural thresholds
input double SW_B2_BOS_Strength_Threshold     = 20.0;
input double SW_B2_CHOCH_Strength_Threshold   = 18.0;
input double SW_B2_FVG_Gap_Threshold_Pips     = 0.1;
input double SW_B2_MSS_Momentum_Threshold     = 0.2;

// Pullback
input double SW_B2_Pullback_Quality_Threshold = 0.1;

// Range density
input double SW_B2_Range_Density_Threshold    = 0.15;

// Shock / stop-hunt
input double SW_B2_StopHunt_SCAI_Threshold    = 0.6;
input double SW_B2_StopHunt_RAV_Threshold     = 0.6;

enum SwingPhaseState
{
   SWING_PHASE_STATE_NONE = 0,
   SWING_PHASE_STATE_CONTINUATION = 1,
   SWING_PHASE_STATE_RANGE_ROTATION = 2,
   SWING_PHASE_STATE_STOP_HUNT_TRANSITION = 3,
   SWING_PHASE_STATE_TRANSITIONAL = 4
  
};

struct Bucket2Phase
{
   // ---------------------------------
   // data state
   // ---------------------------------
   bool   data_available;

   // ---------------------------------
   // raw facts
   // ---------------------------------
   double bos_strength_percent;
   double choch_strength_percent;
   double fvg_delivery_percent;
   double mss_momentum_percent;              // absolute participation strength
   int    mss_direction;                     // -1 / 0 / +1
   double mss_strength_percent;
   double hh_lh_quality_percent;
   double equal_high_low_pressure_percent;
   double structural_detail_clarity_percent;

   double pullback_quality_percent;
   double range_density_percent;
   double shock_anomaly_percent;
   double reversal_absorption_percent;

   // context imports
   int    context_bias_dir;                  // from Bucket 1
   double context_bias_strength_percent;
   double context_trend_dominance_percent;
   double context_transition_risk_percent;
   double context_clarity_percent;

   // ---------------------------------
   // 6 evidence outputs
   // ---------------------------------
   int    phase_state;                       // enum SwingPhaseState
   double continuation_pressure_percent;
   double reversal_pressure_percent;
   double phase_delivery_quality_percent;
   double pullback_maturity_percent;
   double range_rotation_pressure_percent;
   double stop_hunt_transition_risk_percent;
   double phase_inertia_percent;
   double phase_transition_risk_percent;
   double phase_conflict_percent;
   double continuation_probability_percent;

   // ---------------------------------
   // meta evidence
   // ---------------------------------
   double phase_clarity_percent;
   bool   continuation_condition;
   bool   range_condition;
   bool   stop_hunt_condition;
};

double NormalizeThresholdProgress(const double value,const double threshold,const double max_value)
{
   if(max_value <= threshold)
      return 0.0;

   if(value <= threshold)
      return 0.0;
   if(value >= max_value)
      return 100.0;

   double x = (value - threshold) / (max_value - threshold);
   if(x < 0.0)
      x = 0.0;
   if(x > 1.0)
      x = 1.0;
   return x * 100.0;
}

double NormalizeSignedMagnitude(const double value,const double threshold,const double max_abs_value)
{
   double av = MathAbs(value);
   if(max_abs_value <= threshold)
      return 0.0;

   if(av <= threshold)
      return 0.0;
   if(av >= max_abs_value)
      return 100.0;

   double x = (av - threshold) / (max_abs_value - threshold);
   if(x < 0.0)
      x = 0.0;
   if(x > 1.0)
      x = 1.0;
   return x * 100.0;
}

bool RunBucket2_Phase(const FeaturesPayload &f,
                      const Bucket1Context &ctx,
                      Bucket2Phase &phase_out)
{
   // ---------------------------------
   // reset
   // ---------------------------------
   phase_out.data_available = true;

   phase_out.bos_strength_percent           = 0.0;
   phase_out.choch_strength_percent         = 0.0;
   phase_out.fvg_delivery_percent           = 0.0;
   phase_out.mss_momentum_percent           = 0.0;
   phase_out.mss_direction                  = 0;
   phase_out.mss_strength_percent           = 0.0;
   phase_out.hh_lh_quality_percent         = 0.0;
   phase_out.equal_high_low_pressure_percent= 0.0;
   phase_out.structural_detail_clarity_percent = 0.0;
   phase_out.pullback_quality_percent       = 0.0;
   phase_out.range_density_percent          = 0.0;
   phase_out.shock_anomaly_percent          = 0.0;
   phase_out.reversal_absorption_percent    = 0.0;

   phase_out.context_bias_dir               = 0;
   phase_out.context_bias_strength_percent  = 0.0;
   phase_out.context_trend_dominance_percent= 0.0;
   phase_out.context_transition_risk_percent= 0.0;
   phase_out.context_clarity_percent        = 0.0;

   phase_out.phase_state                         = SWING_PHASE_STATE_NONE;
   phase_out.continuation_pressure_percent       = 0.0;
   phase_out.reversal_pressure_percent           = 0.0;
   phase_out.phase_delivery_quality_percent      = 0.0;
   phase_out.pullback_maturity_percent           = 0.0;
   phase_out.range_rotation_pressure_percent     = 0.0;
   phase_out.stop_hunt_transition_risk_percent   = 0.0;

   phase_out.phase_clarity_percent           = 0.0;
   phase_out.continuation_condition          = false;
   phase_out.range_condition                 = false;
   phase_out.stop_hunt_condition             = false;

   // ---------------------------------
   // import context
   // ---------------------------------
   phase_out.context_bias_dir                = ctx.structure_bias_dir;
   phase_out.context_bias_strength_percent   = ctx.structure_bias_strength_percent;
   phase_out.context_trend_dominance_percent = ctx.trend_dominance_percent;
   phase_out.context_transition_risk_percent = ctx.structural_transition_risk_percent;
   phase_out.context_clarity_percent         = ctx.context_clarity_percent;

   // ---------------------------------
   // raw facts extraction
   // ---------------------------------
   phase_out.bos_strength_percent =
      NormalizeThresholdProgress(f.ict_bos_strength,
                                 SW_B2_BOS_Strength_Threshold,
                                 100.0);

   phase_out.choch_strength_percent =
      NormalizeThresholdProgress(f.ict_choch_score,
                                 SW_B2_CHOCH_Strength_Threshold,
                                 100.0);

   phase_out.fvg_delivery_percent =
      NormalizeThresholdProgress(f.ict_fvg_gap_size,
                                 SW_B2_FVG_Gap_Threshold_Pips,
                                 SW_B2_FVG_Gap_Threshold_Pips * 5.0);

   phase_out.mss_momentum_percent =
      NormalizeSignedMagnitude(f.ict_mss_momentum,
                               SW_B2_MSS_Momentum_Threshold,
                               1.0);

   double micro_break_strength_phase = NormalizeThresholdProgress(f.ict_micro_structure_break_strength,0.20,1.50);
   phase_out.mss_strength_percent = ClampToRange((phase_out.mss_momentum_percent * 0.70) + (micro_break_strength_phase * 0.30),0.0,100.0);

   phase_out.choch_strength_percent = ClampToRange(
      (NormalizeThresholdProgress(f.ict_choch_score,20.0,100.0) * 0.70) +
      (ClampToRange(f.scalp_micro_choch_score * 100.0,0.0,100.0) * 0.30),
      0.0,100.0);

   phase_out.hh_lh_quality_percent = ClampToRange(
      (phase_out.bos_strength_percent * 0.35) +
      (phase_out.mss_strength_percent * 0.35) +
      (NormalizeThresholdProgress(f.regime_tci,0.20,1.50) * 0.30),
      0.0,100.0);

   phase_out.equal_high_low_pressure_percent = ClampToRange(
      (NormalizeThresholdProgress(f.scalp_equal_high_low_pressure,2.0,12.0) * 0.60) +
      (NormalizeThresholdProgress(f.regime_meh_mel,0.20,1.00) * 0.40),
      0.0,100.0);

   phase_out.structural_detail_clarity_percent = ClampToRange(
      (phase_out.mss_strength_percent * 0.35) +
      (phase_out.choch_strength_percent * 0.25) +
      (phase_out.hh_lh_quality_percent * 0.20) +
      ((100.0 - phase_out.equal_high_low_pressure_percent) * 0.20),
      0.0,100.0);

   if(f.ict_mss_momentum > 0.0)
      phase_out.mss_direction = 1;
   else if(f.ict_mss_momentum < 0.0)
      phase_out.mss_direction = -1;
   else
      phase_out.mss_direction = 0;

   phase_out.pullback_quality_percent =
      NormalizeThresholdProgress(f.regime_pqs,
                                 SW_B2_Pullback_Quality_Threshold,
                                 1.0);

   phase_out.range_density_percent =
      NormalizeThresholdProgress(f.regime_meh_mel,
                                 SW_B2_Range_Density_Threshold,
                                 1.0);

   phase_out.shock_anomaly_percent =
      NormalizeThresholdProgress(f.regime_scai,
                                 SW_B2_StopHunt_SCAI_Threshold,
                                 1.5);

   phase_out.reversal_absorption_percent =
      NormalizeThresholdProgress(f.regime_rav,
                                 SW_B2_StopHunt_RAV_Threshold,
                                 1.5);

   // ---------------------------------
   // evidence 1: continuation pressure
   // uses all continuation-oriented features
   // ---------------------------------
   double directional_alignment = 0.0;
   if(phase_out.context_bias_dir != 0 && phase_out.mss_direction == phase_out.context_bias_dir)
      directional_alignment = 100.0;
   else if(phase_out.context_bias_dir == 0 || phase_out.mss_direction == 0)
      directional_alignment = 50.0;
   else
      directional_alignment = 0.0;

   phase_out.continuation_pressure_percent =
      0.18 * phase_out.bos_strength_percent +
      0.14 * phase_out.fvg_delivery_percent +
      0.14 * phase_out.mss_momentum_percent +
      0.12 * phase_out.pullback_quality_percent +
      0.10 * phase_out.context_bias_strength_percent +
      0.08 * phase_out.context_trend_dominance_percent +
      0.08 * phase_out.mss_strength_percent +
      0.08 * phase_out.hh_lh_quality_percent +
      0.08 * phase_out.structural_detail_clarity_percent +
      0.06 * directional_alignment +
      0.04 * (100.0 - phase_out.equal_high_low_pressure_percent);

   phase_out.continuation_pressure_percent =
      ClampToRange(phase_out.continuation_pressure_percent,0.0,100.0);

   // ---------------------------------
   // evidence 2: reversal pressure
   // CHOCH + MSS + shock/reclaim type environment
   // ---------------------------------
   phase_out.reversal_pressure_percent =
      0.22 * phase_out.choch_strength_percent +
      0.16 * phase_out.mss_momentum_percent +
      0.16 * phase_out.shock_anomaly_percent +
      0.14 * phase_out.reversal_absorption_percent +
      0.10 * phase_out.context_transition_risk_percent +
      0.08 * phase_out.equal_high_low_pressure_percent +
      0.08 * (100.0 - phase_out.context_trend_dominance_percent) +
      0.06 * phase_out.structural_detail_clarity_percent;

   phase_out.reversal_pressure_percent =
      ClampToRange(phase_out.reversal_pressure_percent,0.0,100.0);

   // ---------------------------------
   // evidence 3: phase delivery quality
   // quality of actual price delivery / impulse mechanics
   // ---------------------------------
   phase_out.phase_delivery_quality_percent =
      0.30 * phase_out.fvg_delivery_percent +
      0.28 * phase_out.mss_momentum_percent +
      0.20 * phase_out.bos_strength_percent +
      0.12 * phase_out.pullback_quality_percent +
      0.10 * phase_out.context_clarity_percent;

   phase_out.phase_delivery_quality_percent =
      ClampToRange(phase_out.phase_delivery_quality_percent,0.0,100.0);

   // ---------------------------------
   // evidence 4: pullback maturity
   // quality of retracement / readiness for continuation or transition
   // ---------------------------------
   phase_out.pullback_maturity_percent =
      0.45 * phase_out.pullback_quality_percent +
      0.20 * phase_out.context_bias_strength_percent +
      0.15 * phase_out.context_trend_dominance_percent +
      0.10 * (100.0 - phase_out.shock_anomaly_percent) +
      0.10 * (100.0 - phase_out.range_density_percent);

   phase_out.pullback_maturity_percent =
      ClampToRange(phase_out.pullback_maturity_percent,0.0,100.0);

   // ---------------------------------
   // evidence 5: range rotation pressure
   // density + weak directional structure + transition background
   // ---------------------------------
   phase_out.range_rotation_pressure_percent =
      0.42 * phase_out.range_density_percent +
      0.18 * (100.0 - phase_out.context_trend_dominance_percent) +
      0.14 * (100.0 - phase_out.context_bias_strength_percent) +
      0.14 * phase_out.choch_strength_percent +
      0.12 * phase_out.context_transition_risk_percent;

   phase_out.range_rotation_pressure_percent =
      ClampToRange(phase_out.range_rotation_pressure_percent,0.0,100.0);

   // ---------------------------------
   // evidence 6: stop-hunt / transition risk
   // shock + absorption + CHOCH + phase instability
   // ---------------------------------
   phase_out.stop_hunt_transition_risk_percent =
      0.30 * phase_out.shock_anomaly_percent +
      0.24 * phase_out.reversal_absorption_percent +
      0.18 * phase_out.choch_strength_percent +
      0.14 * phase_out.context_transition_risk_percent +
      0.08 * (100.0 - phase_out.pullback_quality_percent) +
      0.06 * phase_out.range_density_percent;

   phase_out.stop_hunt_transition_risk_percent =
      ClampToRange(phase_out.stop_hunt_transition_risk_percent,0.0,100.0);

   // ---------------------------------
   // auxiliary evidence: phase transition risk
   // ---------------------------------
   phase_out.phase_transition_risk_percent =
      0.45 * phase_out.choch_strength_percent +
      0.30 * phase_out.shock_anomaly_percent +
      0.15 * phase_out.context_transition_risk_percent +
      0.10 * (100.0 - phase_out.continuation_pressure_percent);
   phase_out.phase_transition_risk_percent =
      ClampToRange(phase_out.phase_transition_risk_percent,0.0,100.0);

   // ---------------------------------
   // phase state determination
   // no pass/fail; only analytical classification
   // ---------------------------------
   phase_out.continuation_condition =
      (phase_out.continuation_pressure_percent >= phase_out.reversal_pressure_percent &&
       phase_out.continuation_pressure_percent >= phase_out.range_rotation_pressure_percent);

   phase_out.range_condition =
      (phase_out.range_rotation_pressure_percent > phase_out.continuation_pressure_percent &&
       phase_out.range_rotation_pressure_percent >= phase_out.reversal_pressure_percent);

   phase_out.stop_hunt_condition =
      (phase_out.stop_hunt_transition_risk_percent >= 60.0 &&
       phase_out.reversal_absorption_percent >= 40.0);

   if(phase_out.stop_hunt_condition &&
      phase_out.stop_hunt_transition_risk_percent >= phase_out.continuation_pressure_percent)
   {
      phase_out.phase_state = SWING_PHASE_STATE_STOP_HUNT_TRANSITION;
   }
   else if(phase_out.continuation_condition &&
           phase_out.continuation_pressure_percent >= 55.0)
   {
      phase_out.phase_state = SWING_PHASE_STATE_CONTINUATION;
   }
   else if(phase_out.range_condition &&
           phase_out.range_rotation_pressure_percent >= 50.0)
   {
      phase_out.phase_state = SWING_PHASE_STATE_RANGE_ROTATION;
   }
   else if(phase_out.reversal_pressure_percent >= 50.0)
   {
      phase_out.phase_state = SWING_PHASE_STATE_TRANSITIONAL;
   }
   else
   {
      phase_out.phase_state = SWING_PHASE_STATE_NONE;
   }

   // ---------------------------------
   // meta evidence: phase clarity
   // ---------------------------------
   double top_1 = phase_out.continuation_pressure_percent;
   double top_2 = phase_out.reversal_pressure_percent;
   double top_3 = phase_out.range_rotation_pressure_percent;
   double top_4 = phase_out.stop_hunt_transition_risk_percent;

   double max_1 = top_1;
   if(top_2 > max_1) max_1 = top_2;
   if(top_3 > max_1) max_1 = top_3;
   if(top_4 > max_1) max_1 = top_4;

   double second_1 = 0.0;
   if(top_1 != max_1 && top_1 > second_1) second_1 = top_1;
   if(top_2 != max_1 && top_2 > second_1) second_1 = top_2;
   if(top_3 != max_1 && top_3 > second_1) second_1 = top_3;
   if(top_4 != max_1 && top_4 > second_1) second_1 = top_4;

   double separation = ClampToRange(max_1 - second_1,0.0,100.0);

   phase_out.phase_clarity_percent =
      0.44 * separation +
      0.22 * phase_out.context_clarity_percent +
      0.14 * phase_out.phase_delivery_quality_percent +
      0.10 * phase_out.pullback_maturity_percent +
      0.10 * phase_out.structural_detail_clarity_percent;

   phase_out.phase_clarity_percent =
      ClampToRange(phase_out.phase_clarity_percent,0.0,100.0);

   phase_out.phase_inertia_percent =
      0.40 * phase_out.phase_clarity_percent +
      0.25 * phase_out.continuation_pressure_percent +
      0.20 * phase_out.pullback_maturity_percent +
      0.15 * (100.0 - phase_out.range_density_percent);
   phase_out.phase_inertia_percent =
      ClampToRange(phase_out.phase_inertia_percent,0.0,100.0);

   double conflict_bias = 0.0;
   if(phase_out.context_bias_dir != 0 && phase_out.mss_direction != 0 && phase_out.mss_direction != phase_out.context_bias_dir)
      conflict_bias = 100.0;

   phase_out.phase_conflict_percent =
      0.40 * (100.0 - phase_out.phase_clarity_percent) +
      0.30 * phase_out.equal_high_low_pressure_percent +
      0.30 * conflict_bias;
   phase_out.phase_conflict_percent =
      ClampToRange(phase_out.phase_conflict_percent,0.0,100.0);

   phase_out.continuation_probability_percent =
      0.45 * phase_out.continuation_pressure_percent +
      0.20 * phase_out.phase_clarity_percent +
      0.20 * (phase_out.mss_direction == phase_out.context_bias_dir ? 100.0 : 0.0) +
      0.15 * (100.0 - phase_out.equal_high_low_pressure_percent);
   phase_out.continuation_probability_percent =
      ClampToRange(phase_out.continuation_probability_percent,0.0,100.0);

   return true;
}

//==================================================
// SWING – BUCKET 3: ZONE / PD ARRAY INTELLIGENCE
// New Architecture: Facts + Evidence
//==================================================

input group "SWING – B3: OrderBlock Zone"

input double SW_B3_OB_Max_Distance_Pips          = 20.0;
input double SW_B3_OB_Volume_Ratio_Threshold     = 1.2;
input double SW_B3_OB_Mitigation_Max_Percent     = 30.0;
input double SW_B3_OB_SCP_Threshold              = 0.3;

input group "SWING – B3: Fair Value Gap Zone"

input double SW_B3_FVG_Gap_Threshold_Pips        = 0.5;
input double SW_B3_FVG_NWOG_Max_Dist_Pips        = 25.0;
input double SW_B3_FVG_NWOG_Min_Dist_Pips        = 2.0;
input double SW_B3_FVG_NDOG_Max_Dist_Pips        = 15.0;
input double SW_B3_FVG_NDOG_Min_Dist_Pips        = 1.0;

input group "SWING – B3: Liquidity Cluster Zone"

input double SW_B3_LIQ_MEH_MEL_Threshold         = 0.3;
input double SW_B3_LIQ_SCP_Threshold             = 0.3;

input group "SWING – B3: Final Zone Filter"

input double SW_B3_Min_Zone_Quality              = 20.0;
input bool   SW_B3_Use_PremiumDiscount_For_Range = true;

enum SwingZoneState
{
   SWING_ZONE_STATE_NONE = 0,
   SWING_ZONE_STATE_OB_FAVORED = 1,
   SWING_ZONE_STATE_FVG_FAVORED = 2,
   SWING_ZONE_STATE_LIQ_CLUSTER_FAVORED = 3,
   SWING_ZONE_STATE_MIXED_CONFLUENCE = 4,
   SWING_ZONE_STATE_WEAK = 5
};

struct Bucket3Zone
{
   // ---------------------------------
   // data state
   // ---------------------------------
   bool   data_available;

   // ---------------------------------
   // raw facts: OB
   // ---------------------------------
   double ob_distance_quality_percent;
   double ob_volume_support_percent;
   double ob_mitigation_freshness_percent;
   double ob_liquidity_support_percent;
   double ob_zone_quality_percent;

   // ---------------------------------
   // raw facts: FVG
   // ---------------------------------
   double fvg_gap_quality_percent;
   double fvg_nwog_alignment_percent;
   double fvg_ndog_alignment_percent;
   double fvg_zone_quality_percent;

   // ---------------------------------
   // raw facts: Liquidity Cluster
   // ---------------------------------
   double liq_density_quality_percent;
   double liq_scp_alignment_percent;
   double liq_cluster_quality_percent;

   // ---------------------------------
   // shared raw facts
   // ---------------------------------
   double premium_discount_alignment_percent;
   double mitigation_readiness_percent;
   double liquidity_proximity_percent;
   double directional_zone_alignment_percent;
   double session_liquidity_alignment_percent;
   double daily_liquidity_alignment_percent;
   double weekly_liquidity_alignment_percent;
   double liquidity_map_confluence_percent;
   double breaker_block_confluence_percent;
   double fvg_ob_confluence_percent;
   double pd_confluence_percent;

   // imported context
   int    context_bias_dir;
   double context_bias_strength_percent;
   double context_trend_dominance_percent;
   double context_transition_risk_percent;
   double context_clarity_percent;

   // imported phase
   int    phase_state;
   double continuation_pressure_percent;
   double reversal_pressure_percent;
   double range_rotation_pressure_percent;
   double phase_clarity_percent;

   // ---------------------------------
   // evidence outputs
   // ---------------------------------
   int    zone_state;
   double ob_validity_percent;
   double fvg_validity_percent;
   double liq_cluster_validity_percent;
   double pd_array_confluence_percent;
   double location_efficiency_percent;
   double reaction_probability_percent;
   double zone_conflict_percent;

   // ---------------------------------
   // final selected zone summary
   // ---------------------------------
   bool   selected_zone_available;
   int    selected_zone_type;
   int    selected_zone_side;
   double selected_zone_quality_percent;
   double selected_zone_ref_price;

   double selected_ob_price;
   double selected_fvg_mid;
   double selected_liq_level;

   // ---------------------------------
   // meta
   // ---------------------------------
   double zone_clarity_percent;
};

double NormalizeInverseDistance(const double value,const double max_distance)
{
   if(max_distance <= 0.0)
      return 0.0;

   if(value <= 0.0)
      return 100.0;
   if(value >= max_distance)
      return 0.0;

   double x = 1.0 - (value / max_distance);
   if(x < 0.0)
      x = 0.0;
   if(x > 1.0)
      x = 1.0;

   return x * 100.0;
}

double NormalizeRangeFit(const double value,const double min_value,const double max_value)
{
   if(max_value <= min_value)
      return 0.0;

   if(value < min_value || value > max_value)
      return 0.0;

   double center = (min_value + max_value) * 0.5;
   double half   = (max_value - min_value) * 0.5;

   if(half <= 0.0)
      return 0.0;

   double dist = MathAbs(value - center);
   double x = 1.0 - (dist / half);

   if(x < 0.0)
      x = 0.0;
   if(x > 1.0)
      x = 1.0;

   return x * 100.0;
}

double NormalizeCappedProgress(const double value,const double threshold,const double cap_value)
{
   if(cap_value <= threshold)
      return 0.0;

   if(value <= threshold)
      return 0.0;
   if(value >= cap_value)
      return 100.0;

   double x = (value - threshold) / (cap_value - threshold);
   if(x < 0.0)
      x = 0.0;
   if(x > 1.0)
      x = 1.0;

   return x * 100.0;
}

double NormalizeInversePercentCap(const double value,const double max_percent)
{
   if(max_percent <= 0.0)
      return 0.0;

   if(value <= 0.0)
      return 100.0;
   if(value >= max_percent)
      return 0.0;

   double x = 1.0 - (value / max_percent);
   if(x < 0.0)
      x = 0.0;
   if(x > 1.0)
      x = 1.0;

   return x * 100.0;
}

int ResolveRangeSideFromPD(const double pd_zone_percent)
{
   if(pd_zone_percent < 50.0)
      return SWING_SIDE_BUY;
   if(pd_zone_percent > 50.0)
      return SWING_SIDE_SELL;
   return SWING_SIDE_NONE;
}

int ResolveDirectionalSide(const Bucket1Context &ctx,
                           const bool use_pd_for_range,
                           const double pd_zone_percent)
{
   if(ctx.structure_bias_dir > 0)
      return SWING_SIDE_BUY;
   if(ctx.structure_bias_dir < 0)
      return SWING_SIDE_SELL;

   if(use_pd_for_range)
      return ResolveRangeSideFromPD(pd_zone_percent);

   return SWING_SIDE_NONE;
}

bool RunBucket3_Zones(const FeaturesPayload &f,
                      const Bucket1Context &ctx,
                      const Bucket2Phase &phase_in,
                      Bucket3Zone &zone_out)
{
   // ---------------------------------
   // reset
   // ---------------------------------
   zone_out.data_available                    = true;

   zone_out.ob_distance_quality_percent       = 0.0;
   zone_out.ob_volume_support_percent         = 0.0;
   zone_out.ob_mitigation_freshness_percent   = 0.0;
   zone_out.ob_liquidity_support_percent      = 0.0;
   zone_out.ob_zone_quality_percent           = 0.0;

   zone_out.fvg_gap_quality_percent           = 0.0;
   zone_out.fvg_nwog_alignment_percent        = 0.0;
   zone_out.fvg_ndog_alignment_percent        = 0.0;
   zone_out.fvg_zone_quality_percent          = 0.0;

   zone_out.liq_density_quality_percent       = 0.0;
   zone_out.liq_scp_alignment_percent         = 0.0;
   zone_out.liq_cluster_quality_percent       = 0.0;

   zone_out.premium_discount_alignment_percent= 0.0;
   zone_out.mitigation_readiness_percent      = 0.0;
   zone_out.liquidity_proximity_percent       = 0.0;
   zone_out.directional_zone_alignment_percent= 0.0;
   zone_out.session_liquidity_alignment_percent= 0.0;
   zone_out.daily_liquidity_alignment_percent = 0.0;
   zone_out.weekly_liquidity_alignment_percent= 0.0;
   zone_out.liquidity_map_confluence_percent  = 0.0;
   zone_out.breaker_block_confluence_percent  = 0.0;
   zone_out.fvg_ob_confluence_percent         = 0.0;
   zone_out.pd_confluence_percent             = 0.0;

   zone_out.context_bias_dir                  = 0;
   zone_out.context_bias_strength_percent     = 0.0;
   zone_out.context_trend_dominance_percent   = 0.0;
   zone_out.context_transition_risk_percent   = 0.0;
   zone_out.context_clarity_percent           = 0.0;

   zone_out.phase_state                       = SWING_PHASE_STATE_NONE;
   zone_out.continuation_pressure_percent     = 0.0;
   zone_out.reversal_pressure_percent         = 0.0;
   zone_out.range_rotation_pressure_percent   = 0.0;
   zone_out.phase_clarity_percent             = 0.0;

   zone_out.zone_state                        = SWING_ZONE_STATE_NONE;
   zone_out.ob_validity_percent               = 0.0;
   zone_out.fvg_validity_percent              = 0.0;
   zone_out.liq_cluster_validity_percent      = 0.0;
   zone_out.pd_array_confluence_percent       = 0.0;
   zone_out.location_efficiency_percent       = 0.0;
   zone_out.reaction_probability_percent      = 0.0;
   zone_out.zone_conflict_percent             = 0.0;

   zone_out.selected_zone_available           = false;
   zone_out.selected_zone_type                = ZONE_NONE;
   zone_out.selected_zone_side                = SWING_SIDE_NONE;
   zone_out.selected_zone_quality_percent     = 0.0;
   zone_out.selected_zone_ref_price           = 0.0;

   zone_out.selected_ob_price                 = 0.0;
   zone_out.selected_fvg_mid                  = 0.0;
   zone_out.selected_liq_level                = 0.0;

   zone_out.zone_clarity_percent              = 0.0;

   // ---------------------------------
   // import context
   // ---------------------------------
   zone_out.context_bias_dir                  = ctx.structure_bias_dir;
   zone_out.context_bias_strength_percent     = ctx.structure_bias_strength_percent;
   zone_out.context_trend_dominance_percent   = ctx.trend_dominance_percent;
   zone_out.context_transition_risk_percent   = ctx.structural_transition_risk_percent;
   zone_out.context_clarity_percent           = ctx.context_clarity_percent;

   // ---------------------------------
   // import phase
   // ---------------------------------
   zone_out.phase_state                       = phase_in.phase_state;
   zone_out.continuation_pressure_percent     = phase_in.continuation_pressure_percent;
   zone_out.reversal_pressure_percent         = phase_in.reversal_pressure_percent;
   zone_out.range_rotation_pressure_percent   = phase_in.range_rotation_pressure_percent;
   zone_out.phase_clarity_percent             = phase_in.phase_clarity_percent;

   // ---------------------------------
   // shared raw facts
   // ---------------------------------
   if(zone_out.context_bias_dir == 0)
   {
      zone_out.premium_discount_alignment_percent =
         100.0 - MathAbs(f.ict_premium_discount_zone - 50.0) * 2.0;
   }
   else if(zone_out.context_bias_dir > 0)
   {
      zone_out.premium_discount_alignment_percent =
         ClampToRange((50.0 - f.ict_premium_discount_zone) * 2.0,0.0,100.0);
   }
   else
   {
      zone_out.premium_discount_alignment_percent =
         ClampToRange((f.ict_premium_discount_zone - 50.0) * 2.0,0.0,100.0);
   }

   zone_out.mitigation_readiness_percent =
      NormalizeInversePercentCap(f.ict_mitigation_pct,
                                 SW_B3_OB_Mitigation_Max_Percent);

   zone_out.liquidity_proximity_percent =
      NormalizeCappedProgress(f.regime_scp,
                              MathMin(SW_B3_OB_SCP_Threshold,SW_B3_LIQ_SCP_Threshold),
                              1.0);

   // ---------------------------------
   // Liquidity map: session / daily / weekly highs-lows
   // ---------------------------------
   double session_dist = MathMin(MathAbs(f.price_current - f.price_session_high),
                                 MathAbs(f.price_current - f.price_session_low)) / (f.pip_size + 0.00001);
   double daily_dist   = MathMin(MathAbs(f.price_current - f.price_daily_high),
                                 MathAbs(f.price_current - f.price_daily_low)) / (f.pip_size + 0.00001);
   double weekly_dist  = MathMin(MathAbs(f.price_current - f.price_weekly_high),
                                 MathAbs(f.price_current - f.price_weekly_low)) / (f.pip_size + 0.00001);

   zone_out.session_liquidity_alignment_percent = NormalizeInverseDistance(session_dist, 25.0);
   zone_out.daily_liquidity_alignment_percent   = NormalizeInverseDistance(daily_dist, 35.0);
   zone_out.weekly_liquidity_alignment_percent  = NormalizeInverseDistance(weekly_dist, 45.0);
   zone_out.liquidity_map_confluence_percent = ClampToRange(
      (zone_out.session_liquidity_alignment_percent * 0.35) +
      (zone_out.daily_liquidity_alignment_percent * 0.35) +
      (zone_out.weekly_liquidity_alignment_percent * 0.30),
      0.0,100.0);

   // ---------------------------------
   // OB raw facts
   // ---------------------------------
   zone_out.ob_distance_quality_percent =
      NormalizeInverseDistance(f.ict_breaker_zone_dist,
                               SW_B3_OB_Max_Distance_Pips);

   zone_out.ob_volume_support_percent =
      NormalizeCappedProgress(f.ict_ob_volume_ratio,
                              SW_B3_OB_Volume_Ratio_Threshold,
                              SW_B3_OB_Volume_Ratio_Threshold * 2.0);

   zone_out.ob_mitigation_freshness_percent =
      NormalizeInversePercentCap(f.ict_mitigation_pct,
                                 SW_B3_OB_Mitigation_Max_Percent);

   zone_out.ob_liquidity_support_percent =
      NormalizeCappedProgress(f.regime_scp,
                              SW_B3_OB_SCP_Threshold,
                              1.0);

   zone_out.ob_zone_quality_percent =
      0.34 * zone_out.ob_distance_quality_percent +
      0.24 * zone_out.ob_volume_support_percent +
      0.22 * zone_out.ob_mitigation_freshness_percent +
      0.20 * zone_out.ob_liquidity_support_percent;

   zone_out.ob_zone_quality_percent =
      ClampToRange(zone_out.ob_zone_quality_percent,0.0,100.0);

   // ---------------------------------
   // FVG raw facts
   // ---------------------------------
   zone_out.fvg_gap_quality_percent =
      NormalizeCappedProgress(f.ict_fvg_gap_size,
                              SW_B3_FVG_Gap_Threshold_Pips,
                              SW_B3_FVG_Gap_Threshold_Pips * 4.0);

   zone_out.fvg_nwog_alignment_percent =
      NormalizeRangeFit(f.ict_nwog_dist,
                        SW_B3_FVG_NWOG_Min_Dist_Pips,
                        SW_B3_FVG_NWOG_Max_Dist_Pips);

   zone_out.fvg_ndog_alignment_percent =
      NormalizeRangeFit(f.ict_ndog_dist,
                        SW_B3_FVG_NDOG_Min_Dist_Pips,
                        SW_B3_FVG_NDOG_Max_Dist_Pips);

   zone_out.fvg_zone_quality_percent =
      0.42 * zone_out.fvg_gap_quality_percent +
      0.30 * zone_out.fvg_nwog_alignment_percent +
      0.28 * zone_out.fvg_ndog_alignment_percent;

   zone_out.fvg_zone_quality_percent =
      ClampToRange(zone_out.fvg_zone_quality_percent,0.0,100.0);

   // ---------------------------------
   // Liquidity Cluster raw facts
   // ---------------------------------
   zone_out.liq_density_quality_percent =
      NormalizeCappedProgress(f.regime_meh_mel,
                              SW_B3_LIQ_MEH_MEL_Threshold,
                              1.0);

   zone_out.liq_scp_alignment_percent =
      NormalizeCappedProgress(f.regime_scp,
                              SW_B3_LIQ_SCP_Threshold,
                              1.0);

   zone_out.liq_cluster_quality_percent =
      0.58 * zone_out.liq_density_quality_percent +
      0.42 * zone_out.liq_scp_alignment_percent;

   zone_out.liq_cluster_quality_percent =
      ClampToRange(zone_out.liq_cluster_quality_percent,0.0,100.0);

   // ---------------------------------
   // directional zone alignment
   // ---------------------------------
   int resolved_side = ResolveDirectionalSide(ctx,
                                              SW_B3_Use_PremiumDiscount_For_Range,
                                              f.ict_premium_discount_zone);

   if(resolved_side == SWING_SIDE_NONE)
   {
      zone_out.directional_zone_alignment_percent = 35.0;
   }
   else if(resolved_side == SWING_SIDE_BUY)
   {
      zone_out.directional_zone_alignment_percent =
         ClampToRange((50.0 - f.ict_premium_discount_zone) * 2.0,0.0,100.0);
   }
   else
   {
      zone_out.directional_zone_alignment_percent =
         ClampToRange((f.ict_premium_discount_zone - 50.0) * 2.0,0.0,100.0);
   }

   // ---------------------------------
   // evidence 1/2/3: zone validity by type
   // ---------------------------------
   zone_out.ob_validity_percent =
      0.70 * zone_out.ob_zone_quality_percent +
      0.15 * zone_out.premium_discount_alignment_percent +
      0.15 * zone_out.directional_zone_alignment_percent;

   zone_out.ob_validity_percent =
      ClampToRange(zone_out.ob_validity_percent,0.0,100.0);

   zone_out.fvg_validity_percent =
      0.68 * zone_out.fvg_zone_quality_percent +
      0.18 * zone_out.premium_discount_alignment_percent +
      0.14 * zone_out.directional_zone_alignment_percent;

   zone_out.fvg_validity_percent =
      ClampToRange(zone_out.fvg_validity_percent,0.0,100.0);

   zone_out.liq_cluster_validity_percent =
      0.72 * zone_out.liq_cluster_quality_percent +
      0.16 * zone_out.liquidity_proximity_percent +
      0.12 * zone_out.directional_zone_alignment_percent;

   zone_out.liq_cluster_validity_percent =
      ClampToRange(zone_out.liq_cluster_validity_percent,0.0,100.0);

   // ---------------------------------
   // confluence: premium/discount + FVG/OB/breaker block
   // ---------------------------------
   zone_out.fvg_ob_confluence_percent = ClampToRange(
      (NormalizeInverseDistance(MathAbs(f.price_ob - f.price_fvg_mid) / (f.pip_size + 0.00001), 18.0) * 0.70) +
      (zone_out.premium_discount_alignment_percent * 0.30),
      0.0,100.0);

   zone_out.breaker_block_confluence_percent = ClampToRange(
      (NormalizeInverseDistance(MathMin(MathAbs(f.price_current - f.price_breaker_block_high),
                                         MathAbs(f.price_current - f.price_breaker_block_low)) / (f.pip_size + 0.00001), 20.0) * 0.60) +
      (zone_out.ob_validity_percent * 0.20) +
      (zone_out.premium_discount_alignment_percent * 0.20),
      0.0,100.0);

   zone_out.pd_confluence_percent = ClampToRange(
      (zone_out.premium_discount_alignment_percent * 0.40) +
      (zone_out.fvg_ob_confluence_percent * 0.30) +
      (zone_out.breaker_block_confluence_percent * 0.20) +
      (zone_out.liquidity_map_confluence_percent * 0.10),
      0.0,100.0);

   // ---------------------------------
   // evidence 4: PD array confluence
   // ---------------------------------
   zone_out.pd_array_confluence_percent =
      0.20 * zone_out.ob_validity_percent +
      0.20 * zone_out.fvg_validity_percent +
      0.16 * zone_out.liq_cluster_validity_percent +
      0.16 * zone_out.premium_discount_alignment_percent +
      0.12 * zone_out.liquidity_map_confluence_percent +
      0.08 * zone_out.pd_confluence_percent +
      0.08 * zone_out.context_bias_strength_percent;

   zone_out.pd_array_confluence_percent =
      ClampToRange(zone_out.pd_array_confluence_percent,0.0,100.0);

   // ---------------------------------
   // evidence 5: location efficiency
   // ---------------------------------
   zone_out.location_efficiency_percent =
      0.20 * zone_out.premium_discount_alignment_percent +
      0.18 * zone_out.mitigation_readiness_percent +
      0.16 * zone_out.liquidity_proximity_percent +
      0.14 * zone_out.directional_zone_alignment_percent +
      0.12 * zone_out.liquidity_map_confluence_percent +
      0.10 * zone_out.pd_confluence_percent +
      0.10 * zone_out.context_clarity_percent;

   zone_out.location_efficiency_percent =
      ClampToRange(zone_out.location_efficiency_percent,0.0,100.0);

   // ---------------------------------
   // evidence 6: reaction probability
   // ---------------------------------
   double best_type_validity = zone_out.ob_validity_percent;
   if(zone_out.fvg_validity_percent > best_type_validity)
      best_type_validity = zone_out.fvg_validity_percent;
   if(zone_out.liq_cluster_validity_percent > best_type_validity)
      best_type_validity = zone_out.liq_cluster_validity_percent;

   zone_out.reaction_probability_percent =
      0.28 * best_type_validity +
      0.16 * zone_out.location_efficiency_percent +
      0.14 * zone_out.liquidity_proximity_percent +
      0.12 * zone_out.liquidity_map_confluence_percent +
      0.12 * zone_out.pd_confluence_percent +
      0.10 * zone_out.phase_clarity_percent +
      0.08 * zone_out.continuation_pressure_percent +
      0.08 * (100.0 - zone_out.context_transition_risk_percent);

   zone_out.reaction_probability_percent =
      ClampToRange(zone_out.reaction_probability_percent,0.0,100.0);

   // ---------------------------------
   // evidence 7: zone conflict
   // ---------------------------------
   double v1 = zone_out.ob_validity_percent;
   double v2 = zone_out.fvg_validity_percent;
   double v3 = zone_out.liq_cluster_validity_percent;

   double max_v = v1;
   if(v2 > max_v) max_v = v2;
   if(v3 > max_v) max_v = v3;

   double min_v = v1;
   if(v2 < min_v) min_v = v2;
   if(v3 < min_v) min_v = v3;

   double spread_v = ClampToRange(max_v - min_v,0.0,100.0);

   double near_pair_penalty = 0.0;
   if(MathAbs(v1 - v2) <= 10.0) near_pair_penalty += 20.0;
   if(MathAbs(v1 - v3) <= 10.0) near_pair_penalty += 20.0;
   if(MathAbs(v2 - v3) <= 10.0) near_pair_penalty += 20.0;

   zone_out.zone_conflict_percent =
      ClampToRange((100.0 - spread_v) * 0.55 + near_pair_penalty * 0.45,0.0,100.0);

   // ---------------------------------
   // zone state determination
   // ---------------------------------
   if(best_type_validity < SW_B3_Min_Zone_Quality)
   {
      zone_out.zone_state = SWING_ZONE_STATE_WEAK;
   }
   else
   {
      bool ob_top  = (zone_out.ob_validity_percent  >= zone_out.fvg_validity_percent &&
                      zone_out.ob_validity_percent  >= zone_out.liq_cluster_validity_percent);
      bool fvg_top = (zone_out.fvg_validity_percent >= zone_out.ob_validity_percent &&
                      zone_out.fvg_validity_percent >= zone_out.liq_cluster_validity_percent);
      bool liq_top = (zone_out.liq_cluster_validity_percent >= zone_out.ob_validity_percent &&
                      zone_out.liq_cluster_validity_percent >= zone_out.fvg_validity_percent);

      if(zone_out.zone_conflict_percent >= 65.0)
         zone_out.zone_state = SWING_ZONE_STATE_MIXED_CONFLUENCE;
      else if(ob_top)
         zone_out.zone_state = SWING_ZONE_STATE_OB_FAVORED;
      else if(fvg_top)
         zone_out.zone_state = SWING_ZONE_STATE_FVG_FAVORED;
      else if(liq_top)
         zone_out.zone_state = SWING_ZONE_STATE_LIQ_CLUSTER_FAVORED;
      else
         zone_out.zone_state = SWING_ZONE_STATE_NONE;
   }

   // ---------------------------------
   // selected zone summary
   // analytical selection remains, but no hard pass logic
   // ---------------------------------
   int    selected_type      = ZONE_NONE;
   double selected_validity  = 0.0;
   double selected_ref_price = 0.0;

   if(zone_out.ob_validity_percent >= selected_validity)
   {
      selected_validity  = zone_out.ob_validity_percent;
      selected_type      = ZONE_OB;
      selected_ref_price = f.price_ob;
   }

   if(zone_out.fvg_validity_percent > selected_validity)
   {
      selected_validity  = zone_out.fvg_validity_percent;
      selected_type      = ZONE_FVG;
      selected_ref_price = f.price_fvg_mid;
   }

   if(zone_out.liq_cluster_validity_percent > selected_validity)
   {
      selected_validity  = zone_out.liq_cluster_validity_percent;
      selected_type      = ZONE_LIQ_CLUSTER;
      selected_ref_price = f.price_liq_level;
   }

   zone_out.selected_ob_price  = f.price_ob;
   zone_out.selected_fvg_mid   = f.price_fvg_mid;
   zone_out.selected_liq_level = f.price_liq_level;

   zone_out.selected_zone_type            = selected_type;
   zone_out.selected_zone_side            = resolved_side;
   zone_out.selected_zone_quality_percent = ClampToRange(
      (selected_validity * 0.82) +
      (zone_out.liquidity_map_confluence_percent * 0.10) +
      (zone_out.pd_confluence_percent * 0.08),
      0.0,100.0);
   zone_out.selected_zone_ref_price       = selected_ref_price;
   zone_out.selected_zone_available       =
      (selected_type != ZONE_NONE &&
       resolved_side != SWING_SIDE_NONE &&
       selected_validity >= SW_B3_Min_Zone_Quality);

   // ---------------------------------
   // meta: zone clarity
   // ---------------------------------
   double top_1 = zone_out.ob_validity_percent;
   double top_2 = zone_out.fvg_validity_percent;
   double top_3 = zone_out.liq_cluster_validity_percent;

   double max_1 = top_1;
   if(top_2 > max_1) max_1 = top_2;
   if(top_3 > max_1) max_1 = top_3;

   double second_1 = 0.0;
   if(top_1 != max_1 && top_1 > second_1) second_1 = top_1;
   if(top_2 != max_1 && top_2 > second_1) second_1 = top_2;
   if(top_3 != max_1 && top_3 > second_1) second_1 = top_3;

   double separation = ClampToRange(max_1 - second_1,0.0,100.0);

   zone_out.zone_clarity_percent =
      0.36 * separation +
      0.20 * zone_out.context_clarity_percent +
      0.16 * zone_out.phase_clarity_percent +
      0.14 * zone_out.liquidity_map_confluence_percent +
      0.14 * zone_out.pd_confluence_percent +
      0.14 * (100.0 - zone_out.zone_conflict_percent);

   zone_out.zone_clarity_percent =
      ClampToRange(zone_out.zone_clarity_percent,0.0,100.0);

   return true;
}


//==================================================
// SWING – BUCKET 4: LIQUIDITY SPECIALIST
// New Architecture: Facts + Evidence
//==================================================

input group "SWING – B4: Base From Zone"

input double SW_B4_Zone_Quality_Max_Weight     = 30.0;
input double SW_B4_Zone_Quality_Scale          = 0.3;

input group "SWING – B4: Liquidity Flow"

input double SW_B4_Sweep_MehMel_Threshold      = 0.20;
input double SW_B4_Sweep_SCP_Threshold         = 0.25;
input double SW_B4_Sweep_Base_Weight           = 40.0;

input double SW_B4_Reclaim_Min_Score           = 0.10;
input double SW_B4_Reclaim_Base_Weight         = 40.0;

input double SW_B4_StopRun_SCAI_Threshold      = 0.60;
input double SW_B4_StopRun_Disp_Threshold      = 0.70;
input double SW_B4_StopRun_Base_Weight         = 60.0;

input double SW_B4_Trap_Wick_Prog_Threshold    = 0.60;
input double SW_B4_Trap_MehMel_Threshold       = 0.25;
input double SW_B4_Trap_Base_Weight            = 60.0;

input double SW_B4_Min_Any_Score_To_Pass       = 10.0;

input group "SWING – B4: Activation Thresholds"

input double SW_B4_Activation_Trend            = 50.0;
input double SW_B4_Activation_Range            = 55.0;
input double SW_B4_Activation_StopHunt         = 60.0;

input double SW_B4_Context_Mismatch_Factor     = 0.9;

enum SwingLiquidityState
{
   SWING_LIQUIDITY_STATE_NONE = 0,
   SWING_LIQUIDITY_STATE_SWEEP_DOMINANT = 1,
   SWING_LIQUIDITY_STATE_RECLAIM_DOMINANT = 2,
   SWING_LIQUIDITY_STATE_STOPRUN_DOMINANT = 3,
   SWING_LIQUIDITY_STATE_TRAP_DOMINANT = 4,
   SWING_LIQUIDITY_STATE_MIXED = 5,
   SWING_LIQUIDITY_STATE_WEAK = 6
};

enum SwingLiquidityRegime
{
   SWING_LIQ_REGIME_NEUTRAL = 0,
   SWING_LIQ_REGIME_SWEEP = 1,
   SWING_LIQ_REGIME_RECLAIM = 2,
   SWING_LIQ_REGIME_STOPRUN = 3,
   SWING_LIQ_REGIME_TRAP = 4,
   SWING_LIQ_REGIME_MIXED = 5
};

struct Bucket4Liquidity
{
   // ---------------------------------
   // data state
   // ---------------------------------
   bool   data_available;

   // ---------------------------------
   // raw facts
   // ---------------------------------
   double zone_anchor_quality_percent;

   double sweep_strength_percent;
   bool   sweep_detected_flag;
   bool   sweep_up;
   bool   sweep_down;

   double reclaim_strength_percent;
   bool   reclaim_confirmed_flag;

   double stoprun_intensity_percent;
   bool   stoprun_detected_flag;

   double trap_wick_strength_percent;
   bool   trap_buy;
   bool   trap_sell;

   double displacement_strength_percent;
   double displacement_bias_percent;

   // imported context / phase / zone
   int    context_bias_dir;
   double context_bias_strength_percent;
   double context_transition_risk_percent;
   double context_clarity_percent;

   int    phase_state;
   double continuation_pressure_percent;
   double reversal_pressure_percent;
   double stop_hunt_transition_risk_percent;
   double phase_clarity_percent;

   int    zone_type;
   int    zone_side;
   double zone_quality_percent;
   double zone_clarity_percent;
   double zone_conflict_percent;
   double reaction_probability_percent;

   double session_liquidity_strength_percent;
   double daily_liquidity_strength_percent;
   double weekly_liquidity_strength_percent;
   double real_liquidity_map_percent;
   double pd_confluence_percent;
   double breaker_block_confluence_percent;

   // ---------------------------------
   // evidence outputs
   // ---------------------------------
   int    liquidity_state;
   double zone_to_liquidity_conversion_percent;
   double reclaim_after_sweep_alignment_percent;
   double stoprun_displacement_alignment_percent;
   double sweep_reclaim_coherence_percent;
   double liquidity_acceptance_percent;
   double liquidity_rejection_percent;
   double liquidity_event_persistence_percent;
   double liquidity_side_confirmation_percent;
   double trap_deception_risk_percent;
   double liquidity_pressure_percent;
   int    liquidity_regime_state;
   double directional_pressure_confidence_percent;

   // ---------------------------------
   // meta evidence
   // ---------------------------------
   double liquidity_event_clarity_percent;
   double cross_signal_agreement_percent;
   double liquidity_conflict_percent;
   double false_sweep_risk_percent;
   double failed_reclaim_risk_percent;
   double exhaustive_stoprun_risk_percent;
   double trap_noise_risk_percent;
};

double NormalizeWeightedBase(const double value,const double scale,const double max_weight)
{
   if(scale <= 0.0 || max_weight <= 0.0)
      return 0.0;

   double raw = value * scale;
   double capped = MathMin(max_weight, raw);

   return ClampToRange((capped / max_weight) * 100.0,0.0,100.0);
}

double NormalizeWeightedThresholdBlend(const double value_a,const double threshold_a,
                                       const double value_b,const double threshold_b,
                                       const double base_weight)
{
   if(threshold_a <= 0.0 || threshold_b <= 0.0 || base_weight <= 0.0)
      return 0.0;

   if(value_a <= threshold_a || value_b <= threshold_b)
      return 0.0;

   double norm_a = value_a / threshold_a;
   double norm_b = value_b / threshold_b;

   double raw = base_weight * MathMin(1.0, 0.5 * norm_a + 0.5 * norm_b);
   double pct = (MathMin(100.0, raw) / 100.0) * 100.0;

   return ClampToRange(pct,0.0,100.0);
}

double NormalizeReclaimStrength(const double reclaim_score,const double reclaim_threshold,
                                const double displacement_abs,const double displacement_threshold,
                                const double base_weight)
{
   if(reclaim_threshold <= 0.0 || displacement_threshold <= 0.0 || base_weight <= 0.0)
      return 0.0;

   if(reclaim_score <= reclaim_threshold)
      return 0.0;

   double norm_reclaim = reclaim_score / reclaim_threshold;
   double norm_disp    = displacement_abs / displacement_threshold;

   double raw = base_weight * MathMin(1.0, 0.6 * norm_reclaim + 0.4 * norm_disp);
   return ClampToRange(MathMin(100.0, raw),0.0,100.0);
}

double ResolveExpectedDisplacementDir(const int context_bias_dir,const int zone_side)
{
   if(zone_side == SWING_SIDE_BUY)
      return 1.0;
   if(zone_side == SWING_SIDE_SELL)
      return -1.0;

   if(context_bias_dir > 0)
      return 1.0;
   if(context_bias_dir < 0)
      return -1.0;

   return 0.0;
}

bool RunBucket4_Liquidity(const FeaturesPayload &f,
                          const Bucket1Context &ctx,
                          const Bucket2Phase   &phase,
                          const Bucket3Zone    &zone,
                          Bucket4Liquidity     &liq_out)
{
   // ---------------------------------
   // reset
   // ---------------------------------
   liq_out.data_available                         = true;

   liq_out.zone_anchor_quality_percent            = 0.0;

   liq_out.sweep_strength_percent                 = 0.0;
   liq_out.sweep_detected_flag                    = false;
   liq_out.sweep_up                               = false;
   liq_out.sweep_down                             = false;

   liq_out.reclaim_strength_percent               = 0.0;
   liq_out.reclaim_confirmed_flag                 = false;

   liq_out.stoprun_intensity_percent              = 0.0;
   liq_out.stoprun_detected_flag                  = false;

   liq_out.trap_wick_strength_percent             = 0.0;
   liq_out.trap_buy                               = false;
   liq_out.trap_sell                              = false;

   liq_out.displacement_strength_percent          = 0.0;
   liq_out.displacement_bias_percent              = 0.0;

   liq_out.context_bias_dir                       = 0;
   liq_out.context_bias_strength_percent          = 0.0;
   liq_out.context_transition_risk_percent        = 0.0;
   liq_out.context_clarity_percent                = 0.0;

   liq_out.phase_state                            = SWING_PHASE_STATE_NONE;
   liq_out.continuation_pressure_percent          = 0.0;
   liq_out.reversal_pressure_percent              = 0.0;
   liq_out.stop_hunt_transition_risk_percent      = 0.0;
   liq_out.phase_clarity_percent                  = 0.0;

   liq_out.zone_type                              = ZONE_NONE;
   liq_out.zone_side                              = SWING_SIDE_NONE;
   liq_out.zone_quality_percent                   = 0.0;
   liq_out.zone_clarity_percent                   = 0.0;
   liq_out.zone_conflict_percent                  = 0.0;
   liq_out.reaction_probability_percent           = 0.0;
   liq_out.session_liquidity_strength_percent     = 0.0;
   liq_out.daily_liquidity_strength_percent       = 0.0;
   liq_out.weekly_liquidity_strength_percent      = 0.0;
   liq_out.real_liquidity_map_percent             = 0.0;
   liq_out.pd_confluence_percent                  = 0.0;
   liq_out.breaker_block_confluence_percent       = 0.0;

   liq_out.liquidity_state                        = SWING_LIQUIDITY_STATE_NONE;
   liq_out.zone_to_liquidity_conversion_percent   = 0.0;
   liq_out.reclaim_after_sweep_alignment_percent  = 0.0;
   liq_out.stoprun_displacement_alignment_percent = 0.0;
   liq_out.sweep_reclaim_coherence_percent        = 0.0;
   liq_out.liquidity_acceptance_percent           = 0.0;
   liq_out.liquidity_rejection_percent            = 0.0;
   liq_out.liquidity_event_persistence_percent    = 0.0;
   liq_out.liquidity_side_confirmation_percent    = 0.0;
   liq_out.trap_deception_risk_percent            = 0.0;
   liq_out.liquidity_pressure_percent             = 0.0;
   liq_out.liquidity_regime_state                 = SWING_LIQ_REGIME_NEUTRAL;
   liq_out.directional_pressure_confidence_percent= 0.0;

   liq_out.liquidity_event_clarity_percent        = 0.0;
   liq_out.cross_signal_agreement_percent         = 0.0;
   liq_out.liquidity_conflict_percent             = 0.0;
   liq_out.false_sweep_risk_percent               = 0.0;
   liq_out.failed_reclaim_risk_percent            = 0.0;
   liq_out.exhaustive_stoprun_risk_percent        = 0.0;
   liq_out.trap_noise_risk_percent                = 0.0;

   // ---------------------------------
   // import context
   // ---------------------------------
   liq_out.context_bias_dir                       = ctx.structure_bias_dir;
   liq_out.context_bias_strength_percent          = ctx.structure_bias_strength_percent;
   liq_out.context_transition_risk_percent        = ctx.structural_transition_risk_percent;
   liq_out.context_clarity_percent                = ctx.context_clarity_percent;

   // ---------------------------------
   // import phase
   // ---------------------------------
   liq_out.phase_state                            = phase.phase_state;
   liq_out.continuation_pressure_percent          = phase.continuation_pressure_percent;
   liq_out.reversal_pressure_percent              = phase.reversal_pressure_percent;
   liq_out.stop_hunt_transition_risk_percent      = phase.stop_hunt_transition_risk_percent;
   liq_out.phase_clarity_percent                  = phase.phase_clarity_percent;

   // ---------------------------------
   // import zone
   // ---------------------------------
   liq_out.zone_type                              = zone.selected_zone_type;
   liq_out.zone_side                              = zone.selected_zone_side;
   liq_out.zone_quality_percent                   = zone.selected_zone_quality_percent;
   liq_out.zone_clarity_percent                   = zone.zone_clarity_percent;
   liq_out.zone_conflict_percent                  = zone.zone_conflict_percent;
   liq_out.reaction_probability_percent           = zone.reaction_probability_percent;

   // ---------------------------------
   // early analytical viability
   // ---------------------------------
   if(!zone.selected_zone_available || liq_out.zone_side == SWING_SIDE_NONE)
      return true;

   // ---------------------------------
   // 1) base from zone
   // ---------------------------------
   liq_out.zone_anchor_quality_percent =
      NormalizeWeightedBase(liq_out.zone_quality_percent,
                            SW_B4_Zone_Quality_Scale,
                            SW_B4_Zone_Quality_Max_Weight);

   // real liquidity map from session / daily / weekly highs-lows
   double session_distance = MathMin(MathAbs(f.price_current - f.price_session_high),
                                     MathAbs(f.price_current - f.price_session_low)) / (f.pip_size + 0.00001);
   double daily_distance   = MathMin(MathAbs(f.price_current - f.price_daily_high),
                                     MathAbs(f.price_current - f.price_daily_low)) / (f.pip_size + 0.00001);
   double weekly_distance  = MathMin(MathAbs(f.price_current - f.price_weekly_high),
                                     MathAbs(f.price_current - f.price_weekly_low)) / (f.pip_size + 0.00001);

   liq_out.session_liquidity_strength_percent = NormalizeInverseDistance(session_distance, 25.0);
   liq_out.daily_liquidity_strength_percent   = NormalizeInverseDistance(daily_distance, 35.0);
   liq_out.weekly_liquidity_strength_percent  = NormalizeInverseDistance(weekly_distance, 45.0);
   liq_out.real_liquidity_map_percent = ClampToRange(
      (liq_out.session_liquidity_strength_percent * 0.35) +
      (liq_out.daily_liquidity_strength_percent * 0.35) +
      (liq_out.weekly_liquidity_strength_percent * 0.30),
      0.0,100.0);
   liq_out.pd_confluence_percent = zone.pd_confluence_percent;
   liq_out.breaker_block_confluence_percent = zone.breaker_block_confluence_percent;

   // ---------------------------------
   // 2) sweep / liquidity grab
   // ---------------------------------
   liq_out.sweep_strength_percent =
      NormalizeWeightedThresholdBlend(f.regime_meh_mel,
                                      SW_B4_Sweep_MehMel_Threshold,
                                      f.regime_scp,
                                      SW_B4_Sweep_SCP_Threshold,
                                      SW_B4_Sweep_Base_Weight);

   liq_out.sweep_detected_flag = (liq_out.sweep_strength_percent > 0.0);

   if(liq_out.sweep_detected_flag)
   {
      if(liq_out.zone_side == SWING_SIDE_BUY)
      {
         liq_out.sweep_down = true;
         liq_out.sweep_up   = false;
      }
      else if(liq_out.zone_side == SWING_SIDE_SELL)
      {
         liq_out.sweep_up   = true;
         liq_out.sweep_down = false;
      }
   }

   // ---------------------------------
   // 3) reclaim / reaction
   // ---------------------------------
   liq_out.reclaim_strength_percent =
      NormalizeReclaimStrength(f.ict_liquidity_sweep_reclaim_score,
                               SW_B4_Reclaim_Min_Score,
                               MathAbs(f.ict_displacement_strength),
                               SW_B4_StopRun_Disp_Threshold,
                               SW_B4_Reclaim_Base_Weight);

   liq_out.reclaim_confirmed_flag =
      (f.ict_liquidity_sweep_reclaim_score > SW_B4_Reclaim_Min_Score);

   // ---------------------------------
   // 4) stop run
   // ---------------------------------
   liq_out.stoprun_intensity_percent =
      NormalizeWeightedThresholdBlend(f.regime_scai,
                                      SW_B4_StopRun_SCAI_Threshold,
                                      MathAbs(f.ict_displacement_strength),
                                      SW_B4_StopRun_Disp_Threshold,
                                      SW_B4_StopRun_Base_Weight);

   liq_out.stoprun_detected_flag =
      (f.regime_scai > SW_B4_StopRun_SCAI_Threshold &&
       MathAbs(f.ict_displacement_strength) > SW_B4_StopRun_Disp_Threshold);

   // ---------------------------------
   // 5) trap wicks
   // ---------------------------------
   liq_out.trap_wick_strength_percent =
      NormalizeWeightedThresholdBlend(MathAbs(f.lance_candle_progression),
                                      SW_B4_Trap_Wick_Prog_Threshold,
                                      f.regime_meh_mel,
                                      SW_B4_Trap_MehMel_Threshold,
                                      SW_B4_Trap_Base_Weight);

   if(liq_out.trap_wick_strength_percent > 0.0)
   {
      if(f.lance_candle_progression > 0.0)
      {
         liq_out.trap_buy  = true;
         liq_out.trap_sell = false;
      }
      else
      {
         liq_out.trap_sell = true;
         liq_out.trap_buy  = false;
      }
   }

   // ---------------------------------
   // 6) displacement behavior
   // ---------------------------------
   liq_out.displacement_strength_percent =
      ClampToRange(MathAbs(f.ict_displacement_strength) * 100.0,0.0,100.0);

   double expected_dir = ResolveExpectedDisplacementDir(liq_out.context_bias_dir,
                                                        liq_out.zone_side);

   if(expected_dir == 0.0)
   {
      liq_out.displacement_bias_percent =
         ClampToRange(f.ict_displacement_strength * 100.0,-100.0,100.0);
   }
   else
   {
      liq_out.displacement_bias_percent =
         ClampToRange(expected_dir * f.ict_displacement_strength * 100.0,-100.0,100.0);
   }

   // ---------------------------------
   // evidence 1: zone -> liquidity conversion
   // how much the chosen zone actually produced
   // a readable liquidity response
   // ---------------------------------
   double best_liq_event =
      MathMax(MathMax(liq_out.sweep_strength_percent,
                      liq_out.reclaim_strength_percent),
              MathMax(liq_out.stoprun_intensity_percent,
                      liq_out.trap_wick_strength_percent));

   liq_out.zone_to_liquidity_conversion_percent =
      0.28 * liq_out.zone_anchor_quality_percent +
      0.24 * best_liq_event +
      0.18 * liq_out.reaction_probability_percent +
      0.14 * liq_out.real_liquidity_map_percent +
      0.08 * liq_out.pd_confluence_percent +
      0.08 * liq_out.phase_clarity_percent;

   liq_out.zone_to_liquidity_conversion_percent =
      ClampToRange(liq_out.zone_to_liquidity_conversion_percent,0.0,100.0);

   // ---------------------------------
   // evidence 2: reclaim after sweep alignment
   // ---------------------------------
   double sweep_reclaim_link = 0.0;
   if(liq_out.sweep_detected_flag && liq_out.reclaim_confirmed_flag)
      sweep_reclaim_link = 100.0;
   else if(liq_out.reclaim_confirmed_flag)
      sweep_reclaim_link = 50.0;

   liq_out.reclaim_after_sweep_alignment_percent =
      0.44 * liq_out.reclaim_strength_percent +
      0.30 * liq_out.sweep_strength_percent +
      0.14 * sweep_reclaim_link +
      0.12 * liq_out.zone_anchor_quality_percent;

   liq_out.reclaim_after_sweep_alignment_percent =
      ClampToRange(liq_out.reclaim_after_sweep_alignment_percent,0.0,100.0);

   // ---------------------------------
   // evidence 3: stoprun displacement alignment
   // ---------------------------------
   double disp_alignment = 0.0;
   if(liq_out.displacement_bias_percent > 0.0)
      disp_alignment = liq_out.displacement_strength_percent;
   else if(liq_out.displacement_bias_percent < 0.0)
      disp_alignment = 100.0 - liq_out.displacement_strength_percent;
   else
      disp_alignment = 50.0;

   liq_out.stoprun_displacement_alignment_percent =
      0.48 * liq_out.stoprun_intensity_percent +
      0.28 * disp_alignment +
      0.14 * liq_out.zone_anchor_quality_percent +
      0.10 * liq_out.stop_hunt_transition_risk_percent;

   liq_out.stoprun_displacement_alignment_percent =
      ClampToRange(liq_out.stoprun_displacement_alignment_percent,0.0,100.0);

   double sweep_reclaim_coherence = 0.0;
   if(liq_out.sweep_detected_flag && liq_out.reclaim_confirmed_flag)
      sweep_reclaim_coherence = 100.0;
   else if(liq_out.reclaim_confirmed_flag)
      sweep_reclaim_coherence = 70.0;
   else if(liq_out.sweep_detected_flag)
      sweep_reclaim_coherence = 45.0;

   liq_out.sweep_reclaim_coherence_percent =
      ClampToRange(0.55 * sweep_reclaim_coherence +
                   0.25 * liq_out.reclaim_after_sweep_alignment_percent +
                   0.20 * liq_out.zone_anchor_quality_percent,0.0,100.0);

   liq_out.liquidity_acceptance_percent =
      ClampToRange(0.34 * liq_out.reclaim_after_sweep_alignment_percent +
                   0.24 * liq_out.stoprun_displacement_alignment_percent +
                   0.22 * liq_out.directional_pressure_confidence_percent +
                   0.20 * liq_out.zone_to_liquidity_conversion_percent,0.0,100.0);

   liq_out.liquidity_rejection_percent =
      ClampToRange(0.40 * liq_out.trap_deception_risk_percent +
                   0.30 * liq_out.false_sweep_risk_percent +
                   0.30 * (100.0 - liq_out.reclaim_after_sweep_alignment_percent),0.0,100.0);

   liq_out.liquidity_event_persistence_percent =
      ClampToRange(0.35 * liq_out.real_liquidity_map_percent +
                   0.25 * liq_out.cross_signal_agreement_percent +
                   0.20 * liq_out.phase_clarity_percent +
                   0.20 * liq_out.pd_confluence_percent,0.0,100.0);

   double side_alignment = 50.0;
   if(liq_out.zone_side == SWING_SIDE_BUY && liq_out.liquidity_pressure_percent > 0.0)
      side_alignment = 100.0;
   else if(liq_out.zone_side == SWING_SIDE_SELL && liq_out.liquidity_pressure_percent < 0.0)
      side_alignment = 100.0;
   else if((liq_out.zone_side == SWING_SIDE_BUY && liq_out.liquidity_pressure_percent < 0.0) ||
           (liq_out.zone_side == SWING_SIDE_SELL && liq_out.liquidity_pressure_percent > 0.0))
      side_alignment = 0.0;

   liq_out.liquidity_side_confirmation_percent =
      ClampToRange(0.55 * side_alignment +
                   0.25 * liq_out.context_bias_strength_percent +
                   0.20 * liq_out.zone_clarity_percent,0.0,100.0);

   // ---------------------------------
   // evidence 4: trap deception risk
   // ---------------------------------
   double trap_side_penalty = 0.0;
   if(liq_out.zone_side == SWING_SIDE_BUY && liq_out.trap_buy)
      trap_side_penalty = 100.0;
   else if(liq_out.zone_side == SWING_SIDE_SELL && liq_out.trap_sell)
      trap_side_penalty = 100.0;
   else if(liq_out.trap_buy || liq_out.trap_sell)
      trap_side_penalty = 55.0;

   liq_out.trap_deception_risk_percent =
      0.46 * liq_out.trap_wick_strength_percent +
      0.24 * trap_side_penalty +
      0.18 * liq_out.zone_conflict_percent +
      0.12 * liq_out.context_transition_risk_percent;

   liq_out.trap_deception_risk_percent =
      ClampToRange(liq_out.trap_deception_risk_percent,0.0,100.0);

   // ---------------------------------
   // evidence 5: liquidity pressure
   // signed directional outcome
   // ---------------------------------
   double pressure = 0.0;

   if(liq_out.sweep_down && liq_out.reclaim_confirmed_flag)
      pressure += 0.5 * liq_out.reclaim_strength_percent + 0.3 * liq_out.sweep_strength_percent;

   if(liq_out.sweep_up && liq_out.reclaim_confirmed_flag)
      pressure -= 0.5 * liq_out.reclaim_strength_percent + 0.3 * liq_out.sweep_strength_percent;

   pressure += 0.2 * liq_out.displacement_bias_percent;

   liq_out.liquidity_pressure_percent =
      ClampToRange(pressure,-100.0,100.0);

   // ---------------------------------
   // evidence 6: liquidity regime state
   // ---------------------------------
   bool sweep_dom =
      (liq_out.sweep_strength_percent >= liq_out.reclaim_strength_percent &&
       liq_out.sweep_strength_percent >= liq_out.stoprun_intensity_percent &&
       liq_out.sweep_strength_percent >= liq_out.trap_wick_strength_percent);

   bool reclaim_dom =
      (liq_out.reclaim_strength_percent > liq_out.sweep_strength_percent &&
       liq_out.reclaim_strength_percent >= liq_out.stoprun_intensity_percent &&
       liq_out.reclaim_strength_percent >= liq_out.trap_wick_strength_percent);

   bool stoprun_dom =
      (liq_out.stoprun_intensity_percent > liq_out.sweep_strength_percent &&
       liq_out.stoprun_intensity_percent > liq_out.reclaim_strength_percent &&
       liq_out.stoprun_intensity_percent >= liq_out.trap_wick_strength_percent);

   bool trap_dom =
      (liq_out.trap_wick_strength_percent > liq_out.sweep_strength_percent &&
       liq_out.trap_wick_strength_percent > liq_out.reclaim_strength_percent &&
       liq_out.trap_wick_strength_percent > liq_out.stoprun_intensity_percent);

   double top_event = best_liq_event;
   double second_event = 0.0;

   if(liq_out.sweep_strength_percent != top_event && liq_out.sweep_strength_percent > second_event)
      second_event = liq_out.sweep_strength_percent;
   if(liq_out.reclaim_strength_percent != top_event && liq_out.reclaim_strength_percent > second_event)
      second_event = liq_out.reclaim_strength_percent;
   if(liq_out.stoprun_intensity_percent != top_event && liq_out.stoprun_intensity_percent > second_event)
      second_event = liq_out.stoprun_intensity_percent;
   if(liq_out.trap_wick_strength_percent != top_event && liq_out.trap_wick_strength_percent > second_event)
      second_event = liq_out.trap_wick_strength_percent;

   if(top_event < SW_B4_Min_Any_Score_To_Pass)
   {
      liq_out.liquidity_regime_state = SWING_LIQ_REGIME_NEUTRAL;
      liq_out.liquidity_state        = SWING_LIQUIDITY_STATE_WEAK;
   }
   else if((top_event - second_event) <= 10.0)
   {
      liq_out.liquidity_regime_state = SWING_LIQ_REGIME_MIXED;
      liq_out.liquidity_state        = SWING_LIQUIDITY_STATE_MIXED;
   }
   else if(stoprun_dom)
   {
      liq_out.liquidity_regime_state = SWING_LIQ_REGIME_STOPRUN;
      liq_out.liquidity_state        = SWING_LIQUIDITY_STATE_STOPRUN_DOMINANT;
   }
   else if(reclaim_dom)
   {
      liq_out.liquidity_regime_state = SWING_LIQ_REGIME_RECLAIM;
      liq_out.liquidity_state        = SWING_LIQUIDITY_STATE_RECLAIM_DOMINANT;
   }
   else if(sweep_dom)
   {
      liq_out.liquidity_regime_state = SWING_LIQ_REGIME_SWEEP;
      liq_out.liquidity_state        = SWING_LIQUIDITY_STATE_SWEEP_DOMINANT;
   }
   else if(trap_dom)
   {
      liq_out.liquidity_regime_state = SWING_LIQ_REGIME_TRAP;
      liq_out.liquidity_state        = SWING_LIQUIDITY_STATE_TRAP_DOMINANT;
   }
   else
   {
      liq_out.liquidity_regime_state = SWING_LIQ_REGIME_NEUTRAL;
      liq_out.liquidity_state        = SWING_LIQUIDITY_STATE_NONE;
   }

   // ---------------------------------
   // directional pressure confidence
   // ---------------------------------
   liq_out.directional_pressure_confidence_percent =
      0.30 * MathAbs(liq_out.liquidity_pressure_percent) +
      0.22 * liq_out.reclaim_after_sweep_alignment_percent +
      0.18 * liq_out.zone_to_liquidity_conversion_percent +
      0.16 * liq_out.phase_clarity_percent +
      0.14 * liq_out.context_bias_strength_percent;

   liq_out.directional_pressure_confidence_percent =
      ClampToRange(liq_out.directional_pressure_confidence_percent,0.0,100.0);

   // ---------------------------------
   // cross-signal agreement
   // ---------------------------------
   double bias_alignment = 50.0;
   if(liq_out.context_bias_dir > 0 && liq_out.liquidity_pressure_percent > 0.0)
      bias_alignment = 100.0;
   else if(liq_out.context_bias_dir < 0 && liq_out.liquidity_pressure_percent < 0.0)
      bias_alignment = 100.0;
   else if(liq_out.context_bias_dir != 0 &&
           ((liq_out.context_bias_dir > 0 && liq_out.liquidity_pressure_percent < 0.0) ||
            (liq_out.context_bias_dir < 0 && liq_out.liquidity_pressure_percent > 0.0)))
      bias_alignment = 0.0;

   liq_out.cross_signal_agreement_percent =
      0.30 * bias_alignment +
      0.24 * liq_out.phase_clarity_percent +
      0.24 * liq_out.zone_clarity_percent +
      0.22 * liq_out.directional_pressure_confidence_percent;

   liq_out.cross_signal_agreement_percent =
      ClampToRange(liq_out.cross_signal_agreement_percent,0.0,100.0);

   // ---------------------------------
   // risks and conflict
   // ---------------------------------
   liq_out.false_sweep_risk_percent =
      ClampToRange(0.60 * liq_out.sweep_strength_percent +
                   0.40 * (100.0 - liq_out.reclaim_strength_percent),0.0,100.0);

   liq_out.failed_reclaim_risk_percent =
      ClampToRange(0.62 * liq_out.reclaim_strength_percent +
                   0.22 * liq_out.zone_conflict_percent +
                   0.16 * (100.0 - liq_out.displacement_strength_percent),0.0,100.0);

   liq_out.exhaustive_stoprun_risk_percent =
      ClampToRange(0.58 * liq_out.stoprun_intensity_percent +
                   0.24 * liq_out.context_transition_risk_percent +
                   0.18 * liq_out.trap_wick_strength_percent,0.0,100.0);

   liq_out.trap_noise_risk_percent =
      ClampToRange(0.56 * liq_out.trap_wick_strength_percent +
                   0.24 * liq_out.zone_conflict_percent +
                   0.20 * (100.0 - liq_out.context_clarity_percent),0.0,100.0);

   liq_out.liquidity_conflict_percent =
      ClampToRange(0.42 * (100.0 - MathAbs(liq_out.liquidity_pressure_percent)) +
                   0.30 * zone.zone_conflict_percent +
                   0.28 * MathMax(MathAbs(liq_out.sweep_strength_percent - liq_out.reclaim_strength_percent),
                                  MathAbs(liq_out.stoprun_intensity_percent - liq_out.trap_wick_strength_percent)),0.0,100.0);

   liq_out.liquidity_event_clarity_percent =
      0.28 * (top_event - second_event < 0.0 ? 0.0 : top_event - second_event) +
      0.22 * liq_out.cross_signal_agreement_percent +
      0.20 * liq_out.zone_clarity_percent +
      0.16 * liq_out.real_liquidity_map_percent +
      0.14 * liq_out.pd_confluence_percent +
      0.14 * (100.0 - liq_out.liquidity_conflict_percent);

   liq_out.liquidity_event_clarity_percent =
      ClampToRange(liq_out.liquidity_event_clarity_percent,0.0,100.0);

   return true;
}

//==================================================
// SWING – BUCKET 5: ORDERFLOW SPECIALIST
// New Architecture: Facts + Evidence
//==================================================

input group "SWING – B5: Legacy Compatibility"

input double SW_B5_Entry_Offset_Pips          = 0.0;
input double SW_B5_SL_Offset_Pips             = 0.0;
input double SW_B5_TP_RR_Multiplier           = 2.0;

input double SW_B5_Confidence_Boost           = 15.0;
input double SW_B5_Min_Confidence_To_Pass     = 50.0;

enum SwingOrderflowState
{
   SWING_ORDERFLOW_STATE_NONE = 0,
   SWING_ORDERFLOW_STATE_BUY_PRESSURE = 1,
   SWING_ORDERFLOW_STATE_SELL_PRESSURE = 2,
   SWING_ORDERFLOW_STATE_ABSORPTION = 3,
   SWING_ORDERFLOW_STATE_EXHAUSTION = 4,
   SWING_ORDERFLOW_STATE_SHIFTING = 5,
   SWING_ORDERFLOW_STATE_MIXED = 6,
   SWING_ORDERFLOW_STATE_WEAK = 7
};

enum SwingOrderflowRegime
{
   SWING_OF_REGIME_NEUTRAL = 0,
   SWING_OF_REGIME_BUY_PRESSURE = 1,
   SWING_OF_REGIME_SELL_PRESSURE = 2,
   SWING_OF_REGIME_ABSORPTION = 3,
   SWING_OF_REGIME_EXHAUSTION = 4,
   SWING_OF_REGIME_REVERSAL_SHIFT = 5,
   SWING_OF_REGIME_CONTINUATION_DRIVE = 6,
   SWING_OF_REGIME_MIXED = 7
};

struct Bucket5Orderflow
{
   // ---------------------------------
   // data state
   // ---------------------------------
   bool   data_available;

   // ---------------------------------
   // raw facts
   // ---------------------------------
   int    zone_side;
   double delta_pressure_percent;          // signed -100..100
   double imbalance_buy_percent;           // 0..100
   double imbalance_sell_percent;          // 0..100
   double imbalance_net_percent;           // signed -100..100
   double absorption_strength_percent;     // 0..100
   double exhaustion_strength_percent;     // 0..100
   double orderflow_shift_percent;         // signed -100..100
   double orderflow_pressure_percent;      // signed -100..100
   int    orderflow_regime_state;

   // ---------------------------------
   // imported context / phase / zone / liquidity
   // ---------------------------------
   int    context_bias_dir;
   double context_bias_strength_percent;
   double context_clarity_percent;
   double context_transition_risk_percent;

   int    phase_state;
   double continuation_pressure_percent;
   double reversal_pressure_percent;
   double stop_hunt_transition_risk_percent;
   double phase_clarity_percent;

   int    zone_type;
   double zone_quality_percent;
   double zone_clarity_percent;
   double zone_conflict_percent;
   double reaction_probability_percent;

   int    liquidity_state;
   int    liquidity_regime_state;
   double liquidity_pressure_percent;
   double directional_pressure_confidence_percent;
   double reclaim_after_sweep_alignment_percent;
   double trap_deception_risk_percent;
   double liquidity_conflict_percent;
   double liquidity_event_clarity_percent;

   // ---------------------------------
   // evidence outputs
   // ---------------------------------
   int    orderflow_state;
   double directional_orderflow_alignment_percent;
   double continuation_drive_percent;
   double reversal_shift_quality_percent;
   double absorption_support_percent;
   double exhaustion_risk_percent;
   double liquidity_to_orderflow_conversion_percent;
   double execution_pressure_confidence_percent;

   // ---------------------------------
   // meta evidence
   // ---------------------------------
   double cross_signal_agreement_percent;
   double orderflow_conflict_percent;
   double orderflow_clarity_percent;
   double pressure_stability_percent;

   // ---------------------------------
   // risk layer
   // ---------------------------------
   double false_shift_risk_percent;
   double absorption_failure_risk_percent;
   double exhaustion_trap_risk_percent;
   double late_pressure_risk_percent;
   double noise_risk_percent;
};

double NormalizeSignedPercent(const double value)
{
   return ClampToRange(value,-100.0,100.0);
}

double NormalizeUnsignedPercent(const double value)
{
   return ClampToRange(value,0.0,100.0);
}

double GetZoneSideDirectionalSign(const int zone_side)
{
   if(zone_side == SWING_SIDE_BUY)
      return 1.0;
   if(zone_side == SWING_SIDE_SELL)
      return -1.0;
   return 0.0;
}

double ResolveBiasAlignmentPercent(const int bias_dir,const double signed_pressure)
{
   if(bias_dir == 0)
      return 50.0;

   if(bias_dir > 0 && signed_pressure > 0.0)
      return 100.0;

   if(bias_dir < 0 && signed_pressure < 0.0)
      return 100.0;

   if((bias_dir > 0 && signed_pressure < 0.0) ||
      (bias_dir < 0 && signed_pressure > 0.0))
      return 0.0;

   return 50.0;
}

bool RunBucket5_Orderflow(const FeaturesPayload   &f,
                          const Bucket1Context    &ctx,
                          const Bucket2Phase      &phase,
                          const Bucket3Zone       &zone,
                          const Bucket4Liquidity  &liq,
                          Bucket5Orderflow        &of_out)
{
   // ---------------------------------
   // reset
   // ---------------------------------
   of_out.data_available                         = true;

   of_out.zone_side                              = SWING_SIDE_NONE;
   of_out.delta_pressure_percent                 = 0.0;
   of_out.imbalance_buy_percent                  = 0.0;
   of_out.imbalance_sell_percent                 = 0.0;
   of_out.imbalance_net_percent                  = 0.0;
   of_out.absorption_strength_percent            = 0.0;
   of_out.exhaustion_strength_percent            = 0.0;
   of_out.orderflow_shift_percent                = 0.0;
   of_out.orderflow_pressure_percent             = 0.0;
   of_out.orderflow_regime_state                 = SWING_OF_REGIME_NEUTRAL;

   of_out.context_bias_dir                       = 0;
   of_out.context_bias_strength_percent          = 0.0;
   of_out.context_clarity_percent                = 0.0;
   of_out.context_transition_risk_percent        = 0.0;

   of_out.phase_state                            = SWING_PHASE_STATE_NONE;
   of_out.continuation_pressure_percent          = 0.0;
   of_out.reversal_pressure_percent              = 0.0;
   of_out.stop_hunt_transition_risk_percent      = 0.0;
   of_out.phase_clarity_percent                  = 0.0;

   of_out.zone_type                              = ZONE_NONE;
   of_out.zone_quality_percent                   = 0.0;
   of_out.zone_clarity_percent                   = 0.0;
   of_out.zone_conflict_percent                  = 0.0;
   of_out.reaction_probability_percent           = 0.0;

   of_out.liquidity_state                        = SWING_LIQUIDITY_STATE_NONE;
   of_out.liquidity_regime_state                 = SWING_LIQ_REGIME_NEUTRAL;
   of_out.liquidity_pressure_percent             = 0.0;
   of_out.directional_pressure_confidence_percent= 0.0;
   of_out.reclaim_after_sweep_alignment_percent  = 0.0;
   of_out.trap_deception_risk_percent            = 0.0;
   of_out.liquidity_conflict_percent             = 0.0;
   of_out.liquidity_event_clarity_percent        = 0.0;

   of_out.orderflow_state                        = SWING_ORDERFLOW_STATE_NONE;
   of_out.directional_orderflow_alignment_percent= 0.0;
   of_out.continuation_drive_percent             = 0.0;
   of_out.reversal_shift_quality_percent         = 0.0;
   of_out.absorption_support_percent             = 0.0;
   of_out.exhaustion_risk_percent                = 0.0;
   of_out.liquidity_to_orderflow_conversion_percent = 0.0;
   of_out.execution_pressure_confidence_percent  = 0.0;

   of_out.cross_signal_agreement_percent         = 0.0;
   of_out.orderflow_conflict_percent             = 0.0;
   of_out.orderflow_clarity_percent              = 0.0;
   of_out.pressure_stability_percent             = 0.0;

   of_out.false_shift_risk_percent               = 0.0;
   of_out.absorption_failure_risk_percent        = 0.0;
   of_out.exhaustion_trap_risk_percent           = 0.0;
   of_out.late_pressure_risk_percent             = 0.0;
   of_out.noise_risk_percent                     = 0.0;

   // ---------------------------------
   // import context
   // ---------------------------------
   of_out.context_bias_dir                       = ctx.structure_bias_dir;
   of_out.context_bias_strength_percent          = ctx.structure_bias_strength_percent;
   of_out.context_clarity_percent                = ctx.context_clarity_percent;
   of_out.context_transition_risk_percent        = ctx.structural_transition_risk_percent;

   // ---------------------------------
   // import phase
   // ---------------------------------
   of_out.phase_state                            = phase.phase_state;
   of_out.continuation_pressure_percent          = phase.continuation_pressure_percent;
   of_out.reversal_pressure_percent              = phase.reversal_pressure_percent;
   of_out.stop_hunt_transition_risk_percent      = phase.stop_hunt_transition_risk_percent;
   of_out.phase_clarity_percent                  = phase.phase_clarity_percent;

   // ---------------------------------
   // import zone
   // ---------------------------------
   of_out.zone_side                              = zone.selected_zone_side;
   of_out.zone_type                              = zone.selected_zone_type;
   of_out.zone_quality_percent                   = zone.selected_zone_quality_percent;
   of_out.zone_clarity_percent                   = zone.zone_clarity_percent;
   of_out.zone_conflict_percent                  = zone.zone_conflict_percent;
   of_out.reaction_probability_percent           = zone.reaction_probability_percent;

   // ---------------------------------
   // import liquidity
   // ---------------------------------
   of_out.liquidity_state                        = liq.liquidity_state;
   of_out.liquidity_regime_state                 = liq.liquidity_regime_state;
   of_out.liquidity_pressure_percent             = liq.liquidity_pressure_percent;
   of_out.directional_pressure_confidence_percent= liq.directional_pressure_confidence_percent;
   of_out.reclaim_after_sweep_alignment_percent  = liq.reclaim_after_sweep_alignment_percent;
   of_out.trap_deception_risk_percent            = liq.trap_deception_risk_percent;
   of_out.liquidity_conflict_percent             = liq.liquidity_conflict_percent;
   of_out.liquidity_event_clarity_percent        = liq.liquidity_event_clarity_percent;

   // ---------------------------------
   // analytical viability
   // ---------------------------------
   if(of_out.zone_side != SWING_SIDE_BUY && of_out.zone_side != SWING_SIDE_SELL)
      return true;

   // ---------------------------------------------------------
   // 1) Raw Orderflow Approx – preserved from old Bucket 5
   // ---------------------------------------------------------

   // 1-1) MSS Momentum -> delta pressure
   of_out.delta_pressure_percent = NormalizeSignedPercent(f.ict_mss_momentum * 100.0);

   // 1-2) Displacement -> Imbalance
   double disp = f.ict_displacement_strength;
   if(MathAbs(disp) < 0.05)
      disp = 0.0;

   if(disp > 0.0)
   {
      of_out.imbalance_buy_percent  = NormalizeUnsignedPercent(disp * 100.0);
      of_out.imbalance_sell_percent = 0.0;
   }
   else if(disp < 0.0)
   {
      of_out.imbalance_sell_percent = NormalizeUnsignedPercent(MathAbs(disp) * 100.0);
      of_out.imbalance_buy_percent  = 0.0;
   }
   else
   {
      of_out.imbalance_buy_percent  = 0.0;
      of_out.imbalance_sell_percent = 0.0;
   }

   of_out.imbalance_net_percent =
      NormalizeSignedPercent(of_out.imbalance_buy_percent - of_out.imbalance_sell_percent);

   // 1-3) Absorption
   if(f.regime_scai > 0.5 && f.ict_liquidity_sweep_reclaim_score > 0.1)
      of_out.absorption_strength_percent = NormalizeUnsignedPercent(70.0 * f.regime_scai);
   else
      of_out.absorption_strength_percent = 0.0;

   // 1-4) Exhaustion
   of_out.exhaustion_strength_percent =
      NormalizeUnsignedPercent(MathAbs(f.lance_candle_progression) * 100.0);

   // 1-5) Orderflow Shift
   of_out.orderflow_shift_percent =
      NormalizeSignedPercent((disp * 0.6 + f.ict_mss_momentum * 0.4) * 100.0);

   // 1-6) Orderflow Pressure
   of_out.orderflow_pressure_percent =
      NormalizeSignedPercent(
         0.4 * of_out.delta_pressure_percent +
         0.4 * of_out.imbalance_net_percent +
         0.2 * of_out.orderflow_shift_percent
      );

   // 1-7) Regime
   if(of_out.absorption_strength_percent > 60.0)
      of_out.orderflow_regime_state = SWING_OF_REGIME_ABSORPTION;
   else if(of_out.exhaustion_strength_percent > 60.0)
      of_out.orderflow_regime_state = SWING_OF_REGIME_EXHAUSTION;
   else if(of_out.orderflow_pressure_percent > 40.0)
      of_out.orderflow_regime_state = SWING_OF_REGIME_BUY_PRESSURE;
   else if(of_out.orderflow_pressure_percent < -40.0)
      of_out.orderflow_regime_state = SWING_OF_REGIME_SELL_PRESSURE;
   else
      of_out.orderflow_regime_state = SWING_OF_REGIME_NEUTRAL;

   // ---------------------------------
   // 2) Evidence: directional orderflow alignment
   // ---------------------------------
   double zone_sign = GetZoneSideDirectionalSign(of_out.zone_side);
   double signed_alignment = zone_sign * of_out.orderflow_pressure_percent;

   of_out.directional_orderflow_alignment_percent =
      NormalizeUnsignedPercent(
         0.45 * MathMax(0.0, signed_alignment) +
         0.20 * of_out.context_bias_strength_percent +
         0.20 * of_out.directional_pressure_confidence_percent +
         0.15 * of_out.zone_quality_percent
      );

   // ---------------------------------
   // 3) Evidence: continuation drive
   // ---------------------------------
   double continuation_sign_bonus = 0.0;
   if(zone_sign * of_out.orderflow_shift_percent > 0.0)
      continuation_sign_bonus = MathAbs(of_out.orderflow_shift_percent);
   else
      continuation_sign_bonus = 0.0;

   of_out.continuation_drive_percent =
      NormalizeUnsignedPercent(
         0.34 * of_out.directional_orderflow_alignment_percent +
         0.26 * of_out.continuation_pressure_percent +
         0.18 * MathMax(0.0, zone_sign * of_out.orderflow_pressure_percent) +
         0.12 * continuation_sign_bonus +
         0.10 * of_out.liquidity_event_clarity_percent
      );

   // ---------------------------------
   // 4) Evidence: reversal shift quality
   // ---------------------------------
   double reversal_shift_sign = 0.0;
   if(zone_sign * of_out.orderflow_shift_percent < 0.0)
      reversal_shift_sign = MathAbs(of_out.orderflow_shift_percent);

   of_out.reversal_shift_quality_percent =
      NormalizeUnsignedPercent(
         0.30 * reversal_shift_sign +
         0.24 * of_out.reversal_pressure_percent +
         0.20 * of_out.reclaim_after_sweep_alignment_percent +
         0.16 * of_out.absorption_strength_percent +
         0.10 * of_out.phase_clarity_percent
      );

   // ---------------------------------
   // 5) Evidence: absorption support
   // ---------------------------------
   of_out.absorption_support_percent =
      NormalizeUnsignedPercent(
         0.42 * of_out.absorption_strength_percent +
         0.24 * of_out.reclaim_after_sweep_alignment_percent +
         0.18 * of_out.zone_quality_percent +
         0.16 * of_out.liquidity_event_clarity_percent
      );

   // ---------------------------------
   // 6) Evidence: exhaustion risk
   // ---------------------------------
   of_out.exhaustion_risk_percent =
      NormalizeUnsignedPercent(
         0.46 * of_out.exhaustion_strength_percent +
         0.18 * of_out.trap_deception_risk_percent +
         0.18 * of_out.context_transition_risk_percent +
         0.18 * of_out.stop_hunt_transition_risk_percent
      );

   // ---------------------------------
   // 7) Evidence: liquidity -> orderflow conversion
   // ---------------------------------
   double liq_of_sync = 0.0;
   if((of_out.liquidity_pressure_percent > 0.0 && of_out.orderflow_pressure_percent > 0.0) ||
      (of_out.liquidity_pressure_percent < 0.0 && of_out.orderflow_pressure_percent < 0.0))
      liq_of_sync = 100.0;
   else if(of_out.liquidity_pressure_percent == 0.0 || of_out.orderflow_pressure_percent == 0.0)
      liq_of_sync = 50.0;
   else
      liq_of_sync = 0.0;

   of_out.liquidity_to_orderflow_conversion_percent =
      NormalizeUnsignedPercent(
         0.34 * liq_of_sync +
         0.26 * of_out.directional_pressure_confidence_percent +
         0.22 * MathAbs(of_out.orderflow_pressure_percent) +
         0.18 * of_out.liquidity_event_clarity_percent
      );

   // ---------------------------------
   // 8) Evidence: execution pressure confidence
   // ---------------------------------
   of_out.execution_pressure_confidence_percent =
      NormalizeUnsignedPercent(
         0.26 * MathAbs(of_out.orderflow_pressure_percent) +
         0.22 * of_out.directional_orderflow_alignment_percent +
         0.18 * of_out.liquidity_to_orderflow_conversion_percent +
         0.14 * of_out.phase_clarity_percent +
         0.10 * of_out.context_clarity_percent +
         0.10 * (100.0 - of_out.zone_conflict_percent)
      );

   // ---------------------------------
   // 9) Meta: cross-signal agreement
   // ---------------------------------
   double bias_alignment = ResolveBiasAlignmentPercent(of_out.context_bias_dir,
                                                       of_out.orderflow_pressure_percent);

   double zone_alignment = 50.0;
   if(zone_sign * of_out.orderflow_pressure_percent > 0.0)
      zone_alignment = 100.0;
   else if(zone_sign * of_out.orderflow_pressure_percent < 0.0)
      zone_alignment = 0.0;

   double liquidity_alignment = 50.0;
   if((of_out.liquidity_pressure_percent > 0.0 && of_out.orderflow_pressure_percent > 0.0) ||
      (of_out.liquidity_pressure_percent < 0.0 && of_out.orderflow_pressure_percent < 0.0))
      liquidity_alignment = 100.0;
   else if((of_out.liquidity_pressure_percent > 0.0 && of_out.orderflow_pressure_percent < 0.0) ||
           (of_out.liquidity_pressure_percent < 0.0 && of_out.orderflow_pressure_percent > 0.0))
      liquidity_alignment = 0.0;

   of_out.cross_signal_agreement_percent =
      NormalizeUnsignedPercent(
         0.26 * bias_alignment +
         0.24 * zone_alignment +
         0.24 * liquidity_alignment +
         0.14 * of_out.phase_clarity_percent +
         0.12 * of_out.context_clarity_percent
      );

   // ---------------------------------
   // 10) Meta: conflict / clarity / stability
   // ---------------------------------
   double internal_divergence =
      MathAbs(of_out.delta_pressure_percent - of_out.imbalance_net_percent);

   of_out.orderflow_conflict_percent =
      NormalizeUnsignedPercent(
         0.34 * internal_divergence +
         0.24 * (100.0 - of_out.cross_signal_agreement_percent) +
         0.22 * of_out.liquidity_conflict_percent +
         0.20 * of_out.zone_conflict_percent
      );

   double dominant_event = 0.0;
   dominant_event = MathMax(dominant_event, MathAbs(of_out.orderflow_pressure_percent));
   dominant_event = MathMax(dominant_event, MathAbs(of_out.orderflow_shift_percent));
   dominant_event = MathMax(dominant_event, of_out.absorption_strength_percent);
   dominant_event = MathMax(dominant_event, of_out.exhaustion_strength_percent);

   double secondary_event = 0.0;
   if(MathAbs(of_out.orderflow_pressure_percent) != dominant_event)
      secondary_event = MathMax(secondary_event, MathAbs(of_out.orderflow_pressure_percent));
   if(MathAbs(of_out.orderflow_shift_percent) != dominant_event)
      secondary_event = MathMax(secondary_event, MathAbs(of_out.orderflow_shift_percent));
   if(of_out.absorption_strength_percent != dominant_event)
      secondary_event = MathMax(secondary_event, of_out.absorption_strength_percent);
   if(of_out.exhaustion_strength_percent != dominant_event)
      secondary_event = MathMax(secondary_event, of_out.exhaustion_strength_percent);

   of_out.orderflow_clarity_percent =
      NormalizeUnsignedPercent(
         0.34 * MathMax(0.0, dominant_event - secondary_event) +
         0.24 * of_out.cross_signal_agreement_percent +
         0.22 * (100.0 - of_out.orderflow_conflict_percent) +
         0.20 * of_out.liquidity_to_orderflow_conversion_percent
      );

   of_out.pressure_stability_percent =
      NormalizeUnsignedPercent(
         0.38 * (100.0 - internal_divergence) +
         0.22 * of_out.cross_signal_agreement_percent +
         0.20 * of_out.execution_pressure_confidence_percent +
         0.20 * (100.0 - of_out.noise_risk_percent)
      );

   // ---------------------------------
   // 11) Risks
   // ---------------------------------
   of_out.false_shift_risk_percent =
      NormalizeUnsignedPercent(
         0.40 * MathAbs(of_out.orderflow_shift_percent) +
         0.24 * (100.0 - of_out.cross_signal_agreement_percent) +
         0.20 * of_out.zone_conflict_percent +
         0.16 * (100.0 - of_out.phase_clarity_percent)
      );

   of_out.absorption_failure_risk_percent =
      NormalizeUnsignedPercent(
         0.46 * of_out.absorption_strength_percent +
         0.20 * (100.0 - of_out.reclaim_after_sweep_alignment_percent) +
         0.18 * of_out.trap_deception_risk_percent +
         0.16 * of_out.liquidity_conflict_percent
      );

   of_out.exhaustion_trap_risk_percent =
      NormalizeUnsignedPercent(
         0.44 * of_out.exhaustion_strength_percent +
         0.22 * of_out.trap_deception_risk_percent +
         0.18 * of_out.context_transition_risk_percent +
         0.16 * of_out.zone_conflict_percent
      );

   of_out.late_pressure_risk_percent =
      NormalizeUnsignedPercent(
         0.34 * MathAbs(of_out.orderflow_pressure_percent) +
         0.24 * of_out.exhaustion_strength_percent +
         0.22 * of_out.stop_hunt_transition_risk_percent +
         0.20 * of_out.context_transition_risk_percent
      );

   of_out.noise_risk_percent =
      NormalizeUnsignedPercent(
         0.34 * of_out.orderflow_conflict_percent +
         0.22 * (100.0 - of_out.phase_clarity_percent) +
         0.22 * (100.0 - of_out.context_clarity_percent) +
         0.22 * of_out.zone_conflict_percent
      );

   // ---------------------------------
   // 12) state / regime refinement
   // ---------------------------------
   if(of_out.execution_pressure_confidence_percent < 20.0)
   {
      of_out.orderflow_state = SWING_ORDERFLOW_STATE_WEAK;
      of_out.orderflow_regime_state = SWING_OF_REGIME_NEUTRAL;
   }
   else if(of_out.absorption_support_percent >= of_out.continuation_drive_percent &&
           of_out.absorption_support_percent >= of_out.reversal_shift_quality_percent &&
           of_out.absorption_strength_percent > 60.0)
   {
      of_out.orderflow_state = SWING_ORDERFLOW_STATE_ABSORPTION;
      of_out.orderflow_regime_state = SWING_OF_REGIME_ABSORPTION;
   }
   else if(of_out.exhaustion_risk_percent >= of_out.continuation_drive_percent &&
           of_out.exhaustion_strength_percent > 60.0)
   {
      of_out.orderflow_state = SWING_ORDERFLOW_STATE_EXHAUSTION;
      of_out.orderflow_regime_state = SWING_OF_REGIME_EXHAUSTION;
   }
   else if(of_out.reversal_shift_quality_percent > 55.0 &&
           of_out.reversal_shift_quality_percent > of_out.continuation_drive_percent)
   {
      of_out.orderflow_state = SWING_ORDERFLOW_STATE_SHIFTING;
      of_out.orderflow_regime_state = SWING_OF_REGIME_REVERSAL_SHIFT;
   }
   else if(of_out.continuation_drive_percent > 55.0 &&
           zone_sign * of_out.orderflow_pressure_percent > 0.0)
   {
      if(of_out.zone_side == SWING_SIDE_BUY)
      {
         of_out.orderflow_state = SWING_ORDERFLOW_STATE_BUY_PRESSURE;
         of_out.orderflow_regime_state = SWING_OF_REGIME_CONTINUATION_DRIVE;
      }
      else
      {
         of_out.orderflow_state = SWING_ORDERFLOW_STATE_SELL_PRESSURE;
         of_out.orderflow_regime_state = SWING_OF_REGIME_CONTINUATION_DRIVE;
      }
   }
   else if(of_out.cross_signal_agreement_percent < 40.0)
   {
      of_out.orderflow_state = SWING_ORDERFLOW_STATE_MIXED;
      of_out.orderflow_regime_state = SWING_OF_REGIME_MIXED;
   }
   else
   {
      if(of_out.orderflow_pressure_percent > 25.0)
         of_out.orderflow_state = SWING_ORDERFLOW_STATE_BUY_PRESSURE;
      else if(of_out.orderflow_pressure_percent < -25.0)
         of_out.orderflow_state = SWING_ORDERFLOW_STATE_SELL_PRESSURE;
      else
         of_out.orderflow_state = SWING_ORDERFLOW_STATE_NONE;
   }

   // ---------------------------------
   // recalc pressure stability now that noise exists
   // ---------------------------------
   of_out.pressure_stability_percent =
      NormalizeUnsignedPercent(
         0.38 * (100.0 - internal_divergence) +
         0.22 * of_out.cross_signal_agreement_percent +
         0.20 * of_out.execution_pressure_confidence_percent +
         0.20 * (100.0 - of_out.noise_risk_percent)
      );

   return true;
}
//-----------------------------------------------------------------
double ResolveDirectionalInvalidationPrice(const int dir,
                                           const double aggressive_entry,
                                           const double balanced_entry,
                                           const double conservative_entry,
                                           const double candidate_a,
                                           const double candidate_b,
                                           const double candidate_c)
{
   double ref_entry = 0.0;

   if(balanced_entry > 0.0)
      ref_entry = balanced_entry;
   else if(aggressive_entry > 0.0)
      ref_entry = aggressive_entry;
   else if(conservative_entry > 0.0)
      ref_entry = conservative_entry;

   if(ref_entry <= 0.0 || dir == 0)
      return 0.0;

   double best = 0.0;

   if(dir > 0)
   {
      // For longs, invalidation must be BELOW entry.
      if(candidate_a > 0.0 && candidate_a < ref_entry)
         best = candidate_a;

      if(candidate_b > 0.0 && candidate_b < ref_entry)
      {
         if(best <= 0.0 || candidate_b > best)
            best = candidate_b;
      }

      if(candidate_c > 0.0 && candidate_c < ref_entry)
      {
         if(best <= 0.0 || candidate_c > best)
            best = candidate_c;
      }
   }
   else if(dir < 0)
   {
      // For shorts, invalidation must be ABOVE entry.
      if(candidate_a > 0.0 && candidate_a > ref_entry)
         best = candidate_a;

      if(candidate_b > 0.0 && candidate_b > ref_entry)
      {
         if(best <= 0.0 || candidate_b < best)
            best = candidate_b;
      }

      if(candidate_c > 0.0 && candidate_c > ref_entry)
      {
         if(best <= 0.0 || candidate_c < best)
            best = candidate_c;
      }
   }

   return best;
}

bool IsInvalidationSideValid(const int dir,
                             const double entry_price,
                             const double invalidation_price)
{
   if(dir == 0 || entry_price <= 0.0 || invalidation_price <= 0.0)
      return false;

   if(dir > 0)
      return (invalidation_price < entry_price);

   if(dir < 0)
      return (invalidation_price > entry_price);

   return false;
}



//+------------------------------------------------------------------+
//| SWING - BUCKET 6: TACTICAL ENTRY SPECIALIST                     |
//| Role: Build a tactical entry blueprint after Buckets 1..5.      |
//| This bucket does NOT rebuild macro context; it refines entry    |
//| model, timing, readiness, and execution risk around a setup.    |
//+------------------------------------------------------------------+

enum SwingEntryState
{
   SW_ENTRY_STATE_UNDEFINED = 0,
   SW_ENTRY_STATE_NOT_READY,
   SW_ENTRY_STATE_BUILDING,
   SW_ENTRY_STATE_READY,
   SW_ENTRY_STATE_MATURE,
   SW_ENTRY_STATE_LATE,
   SW_ENTRY_STATE_INVALID
};

enum SwingEntryTimingState
{
   SW_ENTRY_TIMING_UNDEFINED = 0,
   SW_ENTRY_TIMING_TOO_EARLY,
   SW_ENTRY_TIMING_EARLY_CONFIRMING,
   SW_ENTRY_TIMING_ACTIVE_WINDOW,
   SW_ENTRY_TIMING_RETEST_WINDOW,
   SW_ENTRY_TIMING_LATE_WINDOW,
   SW_ENTRY_TIMING_MISALIGNED
};

enum SwingEntryModel
{
   SW_ENTRY_MODEL_NONE = 0,
   SW_ENTRY_MODEL_CONTINUATION_BREAK,
   SW_ENTRY_MODEL_SWEEP_RECLAIM,
   SW_ENTRY_MODEL_RETEST_CONFIRMATION,
   SW_ENTRY_MODEL_BREAKER_REJECTION,
   SW_ENTRY_MODEL_MICRO_CHOCH_REVERSAL,
   SW_ENTRY_MODEL_OB_MITIGATION
};

input double SW_B6_Min_Execution_Readiness          = 55.0;
input double SW_B6_Min_Timing_Quality               = 50.0;
input double SW_B6_Min_Alignment_Quality            = 55.0;
input double SW_B6_Min_Entry_Clarity                = 50.0;
input double SW_B6_Max_Early_Risk                   = 70.0;
input double SW_B6_Max_Chase_Risk                   = 70.0;
input double SW_B6_Max_Fake_Trigger_Risk            = 72.0;
input double SW_B6_Trigger_Weight                   = 18.0;
input double SW_B6_Displacement_Weight              = 16.0;
input double SW_B6_Reclaim_Weight                   = 16.0;
input double SW_B6_Delta_Velocity_Weight            = 10.0;
input double SW_B6_Breaker_Rejection_Weight         = 10.0;
input double SW_B6_Imbalance_Fill_Weight            = 8.0;
input double SW_B6_Orderflow_Spike_Weight           = 8.0;
input double SW_B6_Micro_CHOCH_Weight               = 8.0;
input double SW_B6_Killzone_Weight                  = 3.0;
input double SW_B6_OB_Mitigation_Weight             = 3.0;
input double SW_B6_Reference_Blend_OB               = 0.45;
input double SW_B6_Reference_Blend_FVG              = 0.35;
input double SW_B6_Reference_Blend_LIQ              = 0.20;

struct Bucket6Entry
{
   bool                 valid;

   // Identity
   int                  zone_side;
   SwingEntryState      entry_state;
   SwingEntryTimingState timing_state;
   SwingEntryModel      entry_model;

   // Imported context from Buckets 1..5
   int                  context_bias_dir;
   double               context_bias_strength_percent;
   double               context_clarity_percent;

   int                  phase_state;
   double               phase_clarity_percent;
   double               continuation_pressure_percent;
   double               reversal_pressure_percent;

   int                  zone_type;
   double               zone_quality_percent;
   double               reaction_probability_percent;
   double               zone_clarity_percent;

   int                  liquidity_state;
   double               liquidity_pressure_percent;
   double               reclaim_after_sweep_alignment_percent;
   double               liquidity_event_clarity_percent;

   int                  orderflow_state;
   double               directional_orderflow_alignment_percent;
   double               execution_pressure_confidence_percent;
   double               orderflow_clarity_percent;
   double               orderflow_conflict_percent;

   // Selected raw tactical features
   double               micro_structure_break_strength_percent;
   double               displacement_strength_percent;
   double               liquidity_sweep_reclaim_score_percent;
   double               delta_momentum_velocity_percent;
   double               breaker_block_rejection_percent;
   double               imbalance_fill_speed_percent;
   double               orderflow_delta_spike_percent;
   double               micro_choch_score_percent;
   double               killzone_factor_percent;
   double               micro_ob_mitigation_percent;

   // Reference prices used to build the entry blueprint
   double               price_ob;
   double               price_fvg_mid;
   double               price_liq_level;
   double               zone_ref_price;
   // HTF POI mapping (distance from selected LTF primitive)
   double               htf_poi_price;
   double               htf_poi_distance_pips;

   // Entry evidence layer
   double               trigger_integrity_percent;
   double               impulse_quality_percent;
   double               reclaim_quality_percent;
   double               retest_quality_percent;
   double               rejection_quality_percent;
   double               timing_window_quality_percent;
   double               model_fit_percent;

   // Readiness layer
   double               execution_readiness_percent;
   double               tactical_alignment_percent;
   double               entry_clarity_percent;
   double               confirmation_depth_percent;

   // Risk layer
   double               early_entry_risk_percent;
   double               chase_risk_percent;
   double               fake_trigger_risk_percent;
   double               retest_failure_risk_percent;
   double               liquidity_whipsaw_risk_percent;

   // Blueprint outputs
   double               preferred_reference_price;
   double               pullback_readiness_percent;
   double               pullback_precision_percent;
   double               pullback_safety_percent;
   double               pullback_degradation_risk_percent;
   double               pullback_selected_entry_price;
   double               aggressive_entry_price;
   double               balanced_entry_price;
   double               conservative_entry_price;
   double               invalidation_reference_price;
   double               entry_efficiency_percent;
   double               blueprint_confidence_percent;

   // ICT execution narrative
   string               pattern_label;
   string               pattern_rationale;
   string               management_note;
};

//---------------------------------------------------------
// Helper utilities
//---------------------------------------------------------
double ClampPercent(const double v)
{
   if(v < 0.0)  return 0.0;
   if(v > 100.0) return 100.0;
   return v;
}

//double NormalizeSignedPercent(const double v)
//{
   // Maps [-1, +1] or comparable normalized values into [0, 100].
 //  return ClampPercent((v + 1.0) * 50.0);
//}

double Mean5(const double a,const double b,const double c,const double d,const double e)
{
   return (a + b + c + d + e) / 5.0;
}

double Mean4(const double a,const double b,const double c,const double d)
{
   return (a + b + c + d) / 4.0;
}

double Mean3(const double a,const double b,const double c)
{
   return (a + b + c) / 3.0;
}

double WeightedEntryReference(const double ob,const double fvg,const double liq)
{
   return (ob * SW_B6_Reference_Blend_OB)
        + (fvg * SW_B6_Reference_Blend_FVG)
        + (liq * SW_B6_Reference_Blend_LIQ);
}

int DirectionalSignFromZoneSide(const int zone_side)
{
   if(zone_side > 0) return +1;
   if(zone_side < 0) return -1;
   return 0;
}

double ResolveDirectionalAgreementPercent(const int zone_side,
                                          const int context_bias_dir,
                                          const double context_bias_strength,
                                          const double directional_orderflow_alignment)
{
   const int side_sign = DirectionalSignFromZoneSide(zone_side);

   if(side_sign == 0 || context_bias_dir == 0)
      return ClampPercent(directional_orderflow_alignment * 0.75);

   if(side_sign == context_bias_dir)
      return ClampPercent((context_bias_strength * 0.45) + (directional_orderflow_alignment * 0.55));

   return ClampPercent((100.0 - context_bias_strength) * 0.55 + directional_orderflow_alignment * 0.45);
}

//---------------------------------------------------------
// Bucket 6 - Tactical Entry Specialist
//---------------------------------------------------------
void RunBucket6_Entry(const FeaturesPayload &f,
                      const CandidateZone &zone,
                      const Bucket1Context &ctx,
                      const Bucket2Phase &phs,
                      const Bucket3Zone &zn3,
                      const Bucket4Liquidity &liq,
                      const Bucket5Orderflow &of,
                      Bucket6Entry &entry)
{
   entry.valid = true;
   entry.pattern_label = "";
   entry.pattern_rationale = "";
   entry.management_note = "";

   // Identity
   entry.zone_side = zone.side;
   entry.entry_state = SW_ENTRY_STATE_UNDEFINED;
   entry.timing_state = SW_ENTRY_TIMING_UNDEFINED;
   entry.entry_model = SW_ENTRY_MODEL_NONE;

   // Imported context
   entry.context_bias_dir = ctx.structure_bias_dir;
   entry.context_bias_strength_percent = ClampPercent(ctx.structure_bias_strength_percent);
   entry.context_clarity_percent = ClampPercent(ctx.context_clarity_percent);

   entry.phase_state = phs.phase_state;
   entry.phase_clarity_percent = ClampPercent(phs.phase_clarity_percent);
   entry.continuation_pressure_percent = ClampPercent(phs.continuation_pressure_percent);
   entry.reversal_pressure_percent = ClampPercent(phs.reversal_pressure_percent);

   entry.zone_type = zn3.selected_zone_type;
   entry.zone_quality_percent = ClampPercent(zn3.selected_zone_quality_percent);
   entry.reaction_probability_percent = ClampPercent(zn3.reaction_probability_percent);
   entry.zone_clarity_percent = ClampPercent(zn3.zone_clarity_percent);

   entry.liquidity_state = liq.liquidity_state;
   entry.liquidity_pressure_percent = ClampPercent(liq.liquidity_pressure_percent);
   entry.reclaim_after_sweep_alignment_percent = ClampPercent(liq.reclaim_after_sweep_alignment_percent);
   entry.liquidity_event_clarity_percent = ClampPercent(liq.liquidity_event_clarity_percent);

   entry.orderflow_state = of.orderflow_state;
   entry.directional_orderflow_alignment_percent = ClampPercent(of.directional_orderflow_alignment_percent);
   entry.execution_pressure_confidence_percent = ClampPercent(of.execution_pressure_confidence_percent);
   entry.orderflow_clarity_percent = ClampPercent(of.orderflow_clarity_percent);
   entry.orderflow_conflict_percent = ClampPercent(of.orderflow_conflict_percent);

   // Selected raw tactical features
   entry.micro_structure_break_strength_percent = ClampPercent(f.ict_micro_structure_break_strength);
   entry.displacement_strength_percent          = ClampPercent(f.ict_displacement_strength);
   entry.liquidity_sweep_reclaim_score_percent = ClampPercent(f.ict_liquidity_sweep_reclaim_score);
   entry.delta_momentum_velocity_percent        = ClampPercent(f.lance_delta_momentum_velocity);
   entry.breaker_block_rejection_percent        = ClampPercent(f.scalp_breaker_block_rejection);
   entry.imbalance_fill_speed_percent           = ClampPercent(f.scalp_imbalance_fill_speed);
   entry.orderflow_delta_spike_percent          = ClampPercent(f.scalp_orderflow_delta_spike);
   entry.micro_choch_score_percent              = ClampPercent(f.scalp_micro_choch_score);
   entry.killzone_factor_percent                = ClampPercent(f.scalp_killzone_factor);
   entry.micro_ob_mitigation_percent            = ClampPercent(f.scalp_micro_ob_mitigation);

      // Reference prices used by execution blueprint
      entry.price_ob        = zone.ob_price;
      entry.price_fvg_mid   = zone.fvg_mid;
      entry.price_liq_level = zone.liq_level;
      entry.zone_ref_price  = zone.ref_price;

      // HTF POI mapping
      entry.htf_poi_price = f.price_htf_poi;
      entry.htf_poi_distance_pips = zone.distance;

   // Pullback feature layer
   const double pb_completion_percent         = ClampPercent(f.pullback_completion_percent);
   const double pb_zone_alignment_score       = ClampPercent(f.pullback_zone_alignment_score * 100.0);
   const double pb_rejection_strength_percent = ClampPercent(f.pullback_rejection_strength_percent);
   const double pb_extreme_depth_risk_percent = ClampPercent(f.pullback_extreme_depth_risk_percent);
   const double pb_structure_cleanliness      = ClampPercent(f.pullback_structure_cleanliness_score * 100.0);
   const double pb_time_decay_score           = ClampPercent(f.pullback_time_decay_score * 100.0);
   const double pb_target_hit_score           = ClampPercent(f.pullback_target_hit_score * 100.0);
   const double pb_post_touch_displacement    = ClampPercent(f.pullback_post_touch_displacement_score * 100.0);
   const double pb_invalidity_proximity_pct   = ClampPercent(f.pullback_invalidity_proximity_percent);
   const double pb_internal_chop_score        = ClampPercent(f.pullback_internal_chop_score * 100.0);

   // Price references from selected zone primitives
   entry.price_ob        = zone.ob_price;
   entry.price_fvg_mid   = zone.fvg_mid;
   entry.price_liq_level = zone.liq_level;
   entry.zone_ref_price  = zone.ref_price;

   // Pullback composite layer
   const double pb_readiness_percent =
      ClampPercent((pb_completion_percent * 0.56) +
                   (pb_time_decay_score * 0.44));

   const double pb_precision_percent =
      ClampPercent((pb_zone_alignment_score * 0.52) +
                   (pb_target_hit_score * 0.48));

   double pb_response_quality_percent =
      ClampPercent((pb_rejection_strength_percent * 0.50) +
                   (pb_post_touch_displacement * 0.50));

   const double pb_safety_percent =
      ClampPercent((pb_structure_cleanliness * 0.28) +
                   ((100.0 - pb_internal_chop_score) * 0.26) +
                   ((100.0 - pb_extreme_depth_risk_percent) * 0.24) +
                   ((100.0 - pb_invalidity_proximity_pct) * 0.22));

   const double pb_degradation_risk_percent =
      ClampPercent((pb_extreme_depth_risk_percent * 0.30) +
                   (pb_invalidity_proximity_pct * 0.26) +
                   (pb_internal_chop_score * 0.24) +
                   ((100.0 - pb_structure_cleanliness) * 0.20));

   entry.pullback_readiness_percent      = pb_readiness_percent;
   entry.pullback_precision_percent      = pb_precision_percent;
   entry.pullback_safety_percent         = pb_safety_percent;
   entry.pullback_degradation_risk_percent = pb_degradation_risk_percent;

   // Response should not dominate when reclaim/retest support is weak.
   const double preliminary_reclaim_quality_percent =
      ClampPercent((entry.liquidity_sweep_reclaim_score_percent * 0.48) +
                   (entry.reclaim_after_sweep_alignment_percent * 0.28) +
                   (pb_response_quality_percent * 0.14) +
                   (pb_precision_percent * 0.10));

   const double preliminary_retest_quality_percent =
      ClampPercent((entry.imbalance_fill_speed_percent * 0.20) +
                   (entry.micro_ob_mitigation_percent * 0.18) +
                   (entry.zone_quality_percent * 0.10) +
                   (pb_precision_percent * 0.22) +
                   (pb_response_quality_percent * 0.12) +
                   (pb_readiness_percent * 0.08) +
                   (pb_safety_percent * 0.10));

   if(preliminary_reclaim_quality_percent < 25.0 && preliminary_retest_quality_percent < 30.0)
      pb_response_quality_percent = ClampPercent(pb_response_quality_percent * 0.70);

   if(pb_safety_percent < 35.0)
      pb_response_quality_percent = ClampPercent(pb_response_quality_percent * 0.80);

   // Tactical evidence
   entry.trigger_integrity_percent =
      ClampPercent((entry.micro_structure_break_strength_percent * 0.44) +
                   (entry.micro_choch_score_percent * 0.30) +
                   (pb_response_quality_percent * 0.14) +
                   (pb_precision_percent * 0.12));

   entry.impulse_quality_percent =
      ClampPercent((entry.displacement_strength_percent * 0.46) +
                   (entry.delta_momentum_velocity_percent * 0.32) +
                   (entry.orderflow_delta_spike_percent * 0.22));

   entry.reclaim_quality_percent =
      ClampPercent((entry.liquidity_sweep_reclaim_score_percent * 0.48) +
                   (entry.reclaim_after_sweep_alignment_percent * 0.28) +
                   (pb_response_quality_percent * 0.14) +
                   (pb_precision_percent * 0.10));

   entry.retest_quality_percent =
      ClampPercent((entry.imbalance_fill_speed_percent * 0.20) +
                   (entry.micro_ob_mitigation_percent * 0.18) +
                   (entry.zone_quality_percent * 0.10) +
                   (pb_precision_percent * 0.22) +
                   (pb_response_quality_percent * 0.12) +
                   (pb_readiness_percent * 0.08) +
                   (pb_safety_percent * 0.10));

   entry.rejection_quality_percent =
      ClampPercent((entry.breaker_block_rejection_percent * 0.28) +
                   (entry.zone_quality_percent * 0.12) +
                   (entry.reaction_probability_percent * 0.16) +
                   (pb_rejection_strength_percent * 0.18) +
                   (pb_post_touch_displacement * 0.12) +
                   (pb_safety_percent * 0.14));

   entry.timing_window_quality_percent =
      ClampPercent((entry.killzone_factor_percent * 0.40) +
                   (entry.liquidity_event_clarity_percent * 0.20) +
                   (entry.orderflow_clarity_percent * 0.20) +
                   (entry.phase_clarity_percent * 0.12) +
                   (pb_readiness_percent * 0.08));

   entry.tactical_alignment_percent =
      ResolveDirectionalAgreementPercent(entry.zone_side,
                                         entry.context_bias_dir,
                                         entry.context_bias_strength_percent,
                                         entry.directional_orderflow_alignment_percent);

   entry.confirmation_depth_percent =
      ClampPercent((entry.trigger_integrity_percent * 0.18) +
                   (entry.impulse_quality_percent * 0.16) +
                   (entry.reclaim_quality_percent * 0.14) +
                   (entry.retest_quality_percent * 0.12) +
                   (entry.execution_pressure_confidence_percent * 0.18) +
                   (pb_readiness_percent * 0.10) +
                   (pb_response_quality_percent * 0.06) +
                   (pb_safety_percent * 0.06));

   // Model fit scoring
   double fit_continuation_break =
      ClampPercent((entry.trigger_integrity_percent * 0.24) +
                   (entry.impulse_quality_percent * 0.24) +
                   (entry.continuation_pressure_percent * 0.18) +
                   (entry.execution_pressure_confidence_percent * 0.12) +
                   (entry.tactical_alignment_percent * 0.12) +
                   (pb_readiness_percent * 0.06) +
                   (pb_precision_percent * 0.04));

   double fit_sweep_reclaim =
      ClampPercent((entry.reclaim_quality_percent * 0.24) +
                   (entry.liquidity_pressure_percent * 0.12) +
                   (entry.reaction_probability_percent * 0.08) +
                   (entry.directional_orderflow_alignment_percent * 0.10) +
                   (entry.trigger_integrity_percent * 0.08) +
                   (entry.timing_window_quality_percent * 0.08) +
                   (pb_precision_percent * 0.12) +
                   (pb_response_quality_percent * 0.10) +
                   (pb_safety_percent * 0.08));

   double fit_retest_confirmation =
      ClampPercent((entry.retest_quality_percent * 0.26) +
                   (pb_precision_percent * 0.20) +
                   (pb_readiness_percent * 0.14) +
                   (pb_response_quality_percent * 0.12) +
                   (pb_safety_percent * 0.10) +
                   (entry.zone_quality_percent * 0.08) +
                   (entry.impulse_quality_percent * 0.05) +
                   (entry.execution_pressure_confidence_percent * 0.05));

   double fit_breaker_rejection =
      ClampPercent((entry.rejection_quality_percent * 0.28) +
                   (pb_response_quality_percent * 0.18) +
                   (pb_precision_percent * 0.10) +
                   (pb_safety_percent * 0.10) +
                   (entry.zone_quality_percent * 0.10) +
                   (entry.reaction_probability_percent * 0.08) +
                   (entry.orderflow_clarity_percent * 0.06) +
                   (entry.tactical_alignment_percent * 0.10));

   double fit_micro_choch_reversal =
      ClampPercent((entry.micro_choch_score_percent * 0.24) +
                   (entry.reversal_pressure_percent * 0.18) +
                   (entry.reclaim_quality_percent * 0.08) +
                   (entry.orderflow_delta_spike_percent * 0.10) +
                   (entry.trigger_integrity_percent * 0.10) +
                   (entry.timing_window_quality_percent * 0.08) +
                   (pb_response_quality_percent * 0.12) +
                   (pb_precision_percent * 0.10));

   double fit_ob_mitigation =
      ClampPercent((entry.micro_ob_mitigation_percent * 0.24) +
                   (entry.retest_quality_percent * 0.20) +
                   (pb_precision_percent * 0.18) +
                   (pb_readiness_percent * 0.10) +
                   (pb_response_quality_percent * 0.08) +
                   (pb_safety_percent * 0.10) +
                   (entry.zone_quality_percent * 0.06) +
                   (entry.reaction_probability_percent * 0.02) +
                   (entry.tactical_alignment_percent * 0.02));

   // Penalize model scores when pullback/tactical harmony is weak.
   double common_model_penalty = 0.0;
   if(pb_safety_percent < 35.0)               common_model_penalty += 6.0;
   if(pb_degradation_risk_percent > 60.0)    common_model_penalty += 6.0;
   if(entry.impulse_quality_percent < 5.0)   common_model_penalty += 8.0;
   if(entry.confirmation_depth_percent < 35.0) common_model_penalty += 6.0;

   fit_continuation_break   = ClampPercent(fit_continuation_break - common_model_penalty);
   fit_sweep_reclaim        = ClampPercent(fit_sweep_reclaim - common_model_penalty);
   fit_retest_confirmation  = ClampPercent(fit_retest_confirmation - common_model_penalty);
   fit_breaker_rejection    = ClampPercent(fit_breaker_rejection - common_model_penalty);
   fit_micro_choch_reversal = ClampPercent(fit_micro_choch_reversal - common_model_penalty);
   fit_ob_mitigation        = ClampPercent(fit_ob_mitigation - common_model_penalty);

   entry.model_fit_percent = fit_continuation_break;
   entry.entry_model = SW_ENTRY_MODEL_CONTINUATION_BREAK;

   if(entry.liquidity_sweep_reclaim_score_percent >= 65.0 &&
      entry.reclaim_quality_percent >= 58.0)
   {
      entry.model_fit_percent = MathMax(entry.model_fit_percent, fit_sweep_reclaim);
      entry.entry_model = SW_ENTRY_MODEL_SWEEP_RECLAIM;
   }

   if(fit_sweep_reclaim > entry.model_fit_percent)
   {
      entry.model_fit_percent = fit_sweep_reclaim;
      entry.entry_model = SW_ENTRY_MODEL_SWEEP_RECLAIM;
   }

   if(entry.micro_ob_mitigation_percent >= 60.0 &&
      entry.retest_quality_percent >= 58.0)
   {
      entry.model_fit_percent = MathMax(entry.model_fit_percent, fit_retest_confirmation);
      entry.entry_model = SW_ENTRY_MODEL_RETEST_CONFIRMATION;
   }

   if(fit_retest_confirmation > entry.model_fit_percent)
   {
      entry.model_fit_percent = fit_retest_confirmation;
      entry.entry_model = SW_ENTRY_MODEL_RETEST_CONFIRMATION;
   }

   if(entry.breaker_block_rejection_percent >= 60.0 &&
      entry.rejection_quality_percent >= 55.0)
   {
      entry.model_fit_percent = MathMax(entry.model_fit_percent, fit_breaker_rejection);
      entry.entry_model = SW_ENTRY_MODEL_BREAKER_REJECTION;
   }

   if(fit_breaker_rejection > entry.model_fit_percent)
   {
      entry.model_fit_percent = fit_breaker_rejection;
      entry.entry_model = SW_ENTRY_MODEL_BREAKER_REJECTION;
   }

   if(entry.micro_choch_score_percent >= 62.0 &&
      entry.reversal_pressure_percent >= 54.0)
   {
      entry.model_fit_percent = MathMax(entry.model_fit_percent, fit_micro_choch_reversal);
      entry.entry_model = SW_ENTRY_MODEL_MICRO_CHOCH_REVERSAL;
   }

   if(fit_micro_choch_reversal > entry.model_fit_percent)
   {
      entry.model_fit_percent = fit_micro_choch_reversal;
      entry.entry_model = SW_ENTRY_MODEL_MICRO_CHOCH_REVERSAL;
   }

   if(entry.micro_ob_mitigation_percent >= 62.0 &&
      entry.retest_quality_percent >= 60.0)
   {
      entry.model_fit_percent = MathMax(entry.model_fit_percent, fit_ob_mitigation);
      entry.entry_model = SW_ENTRY_MODEL_OB_MITIGATION;
   }

   if(fit_ob_mitigation > entry.model_fit_percent)
   {
      entry.model_fit_percent = fit_ob_mitigation;
      entry.entry_model = SW_ENTRY_MODEL_OB_MITIGATION;
   }

   switch(entry.entry_model)
   {
      case SW_ENTRY_MODEL_CONTINUATION_BREAK:
         entry.pattern_label = "ICT Continuation Break";
         entry.pattern_rationale = "Enter on a clean break of structure and a retest or hold of the reaction zone.";
         entry.management_note = "Use the reaction zone as the first invalidation and keep size reduced if the break is still forming.";
         break;
      case SW_ENTRY_MODEL_SWEEP_RECLAIM:
         entry.pattern_label = "ICT Sweep + Reclaim";
         entry.pattern_rationale = "Wait for the liquidity grab to occur and only act once the market reclaims the swept level with confirmation.";
         entry.management_note = "Let the reclaim prove itself; if the sweep is not followed by acceptance, stay out or reduce risk.";
         break;
      case SW_ENTRY_MODEL_RETEST_CONFIRMATION:
         entry.pattern_label = "ICT Retest / Mitigation Confirmation";
         entry.pattern_rationale = "Enter after the price retests a fair value gap, order block, or mitigation zone and shows acceptance.";
         entry.management_note = "Scale only if the retest holds and the reference zone remains intact; do not chase a weak bounce.";
         break;
      case SW_ENTRY_MODEL_BREAKER_REJECTION:
         entry.pattern_label = "ICT Breaker Block Rejection";
         entry.pattern_rationale = "Look for a rejection reaction from a breaker block or a failed continuation into the prior structure.";
         entry.management_note = "The breaker block is the first hard invalidation; if it is violated, exit immediately.";
         break;
      case SW_ENTRY_MODEL_MICRO_CHOCH_REVERSAL:
         entry.pattern_label = "ICT Micro-CHOCH Reversal";
         entry.pattern_rationale = "Trade a short-term structural break and immediate reversal confirmation around the micro-CHOCH.";
         entry.management_note = "Keep invalidation tight and prefer smaller size until the reversal is confirmed by displacement.";
         break;
      case SW_ENTRY_MODEL_OB_MITIGATION:
         entry.pattern_label = "ICT OB Mitigation";
         entry.pattern_rationale = "Enter on mitigation and reaction around the order block where price is expected to respect the zone.";
         entry.management_note = "Defend the mitigation zone aggressively; a clean break invalidates the setup.";
         break;
      default:
         entry.pattern_label = "ICT Generic Pullback";
         entry.pattern_rationale = "Use the selected zone as the primary reference and wait for a clean trigger before acting.";
         entry.management_note = "Keep the invalidation band tight and avoid overcommitting until the trigger is confirmed.";
         break;
   }

   // Readiness
   const double tactical_base_ready =
      ClampPercent((entry.trigger_integrity_percent * 0.22) +
                   (entry.impulse_quality_percent * 0.16) +
                   (entry.reclaim_quality_percent * 0.10) +
                   (entry.retest_quality_percent * 0.12) +
                   (entry.rejection_quality_percent * 0.06) +
                   (entry.confirmation_depth_percent * 0.14) +
                   (entry.timing_window_quality_percent * 0.08) +
                   (entry.tactical_alignment_percent * 0.12));

   const double pullback_support_ready =
      ClampPercent((pb_readiness_percent * 0.34) +
                   (pb_precision_percent * 0.28) +
                   (pb_response_quality_percent * 0.20) +
                   (pb_safety_percent * 0.18));

   entry.execution_readiness_percent =
      ClampPercent((entry.model_fit_percent * 0.16) +
                   (tactical_base_ready * 0.46) +
                   (pullback_support_ready * 0.16) +
                   (entry.zone_quality_percent * 0.06) +
                   (entry.reaction_probability_percent * 0.06) +
                   (entry.context_clarity_percent * 0.05) +
                   (entry.execution_pressure_confidence_percent * 0.05));

   entry.entry_clarity_percent =
      ClampPercent((entry.context_clarity_percent * 0.18) +
                   (entry.phase_clarity_percent * 0.16) +
                   (entry.zone_clarity_percent * 0.18) +
                   (entry.liquidity_event_clarity_percent * 0.15) +
                   (entry.orderflow_clarity_percent * 0.17) +
                   ((100.0 - entry.orderflow_conflict_percent) * 0.10) +
                   (pb_safety_percent * 0.06));

   // Risks
   entry.early_entry_risk_percent =
      ClampPercent((100.0 - entry.trigger_integrity_percent) * 0.18 +
                   (100.0 - entry.confirmation_depth_percent) * 0.16 +
                   (100.0 - entry.timing_window_quality_percent) * 0.10 +
                   entry.reversal_pressure_percent * 0.10 +
                   entry.orderflow_conflict_percent * 0.14 +
                   (100.0 - pb_readiness_percent) * 0.14 +
                   (100.0 - pb_response_quality_percent) * 0.10 +
                   (100.0 - pb_safety_percent) * 0.08);

   entry.chase_risk_percent =
      ClampPercent(entry.impulse_quality_percent * 0.24 +
                   entry.orderflow_delta_spike_percent * 0.14 +
                   (100.0 - entry.retest_quality_percent) * 0.14 +
                   (100.0 - entry.imbalance_fill_speed_percent) * 0.08 +
                   (100.0 - entry.killzone_factor_percent) * 0.08 +
                   (100.0 - pb_precision_percent) * 0.14 +
                   (100.0 - pb_target_hit_score) * 0.10 +
                   pb_invalidity_proximity_pct * 0.08);

   entry.fake_trigger_risk_percent =
      ClampPercent((100.0 - entry.reclaim_quality_percent) * 0.14 +
                   (100.0 - entry.execution_pressure_confidence_percent) * 0.16 +
                   entry.orderflow_conflict_percent * 0.14 +
                   (100.0 - entry.entry_clarity_percent) * 0.10 +
                   (100.0 - entry.trigger_integrity_percent) * 0.14 +
                   (100.0 - pb_response_quality_percent) * 0.12 +
                   (100.0 - pb_precision_percent) * 0.10 +
                   pb_degradation_risk_percent * 0.10);

   entry.retest_failure_risk_percent =
      ClampPercent((100.0 - entry.retest_quality_percent) * 0.24 +
                   (100.0 - entry.zone_quality_percent) * 0.12 +
                   (100.0 - entry.reaction_probability_percent) * 0.08 +
                   entry.orderflow_conflict_percent * 0.10 +
                   pb_extreme_depth_risk_percent * 0.16 +
                   pb_invalidity_proximity_pct * 0.14 +
                   pb_internal_chop_score * 0.08 +
                   (100.0 - pb_safety_percent) * 0.08);

   entry.liquidity_whipsaw_risk_percent =
      ClampPercent((100.0 - entry.reclaim_quality_percent) * 0.20 +
                   (100.0 - entry.liquidity_event_clarity_percent) * 0.14 +
                   (100.0 - entry.tactical_alignment_percent) * 0.12 +
                   entry.orderflow_conflict_percent * 0.12 +
                   (100.0 - pb_safety_percent) * 0.22 +
                   pb_degradation_risk_percent * 0.20);

   // Timing state
   if(entry.early_entry_risk_percent >= 76.0 || pb_readiness_percent < 40.0)
      entry.timing_state = SW_ENTRY_TIMING_TOO_EARLY;
   else if(entry.tactical_alignment_percent < 42.0 || pb_precision_percent < 36.0)
      entry.timing_state = SW_ENTRY_TIMING_MISALIGNED;
   else if(entry.trigger_integrity_percent < 42.0 ||
           entry.confirmation_depth_percent < 44.0 ||
           pb_response_quality_percent < 42.0)
      entry.timing_state = SW_ENTRY_TIMING_EARLY_CONFIRMING;
   else if((entry.retest_quality_percent >= 58.0 &&
            pb_precision_percent >= 56.0 &&
            entry.entry_model != SW_ENTRY_MODEL_CONTINUATION_BREAK) ||
           (entry.entry_model == SW_ENTRY_MODEL_OB_MITIGATION &&
            pb_precision_percent >= 60.0 &&
            pb_safety_percent >= 55.0))
      entry.timing_state = SW_ENTRY_TIMING_RETEST_WINDOW;
   else if(entry.chase_risk_percent >= 74.0 ||
           pb_target_hit_score < 32.0 ||
           pb_degradation_risk_percent >= 72.0)
      entry.timing_state = SW_ENTRY_TIMING_LATE_WINDOW;
   else
      entry.timing_state = SW_ENTRY_TIMING_ACTIVE_WINDOW;

   // Timing guard: advanced timing needs real tactical support.
   if(entry.execution_readiness_percent < 40.0 ||
      tactical_base_ready < 30.0 ||
      entry.impulse_quality_percent < 5.0 ||
      entry.confirmation_depth_percent < 35.0)
   {
      if(entry.early_entry_risk_percent >= 76.0 || pb_readiness_percent < 40.0)
         entry.timing_state = SW_ENTRY_TIMING_TOO_EARLY;
      else if(entry.tactical_alignment_percent < 42.0 || pb_precision_percent < 36.0)
         entry.timing_state = SW_ENTRY_TIMING_MISALIGNED;
      else
         entry.timing_state = SW_ENTRY_TIMING_EARLY_CONFIRMING;
   }

   // Entry state
   if(entry.fake_trigger_risk_percent >= 80.0 ||
      entry.entry_clarity_percent < 35.0 ||
      pb_degradation_risk_percent >= 80.0)
   {
      entry.entry_state = SW_ENTRY_STATE_INVALID;
   }
   else if(entry.execution_readiness_percent < 40.0)
   {
      entry.entry_state = SW_ENTRY_STATE_NOT_READY;
   }
   else if(entry.execution_readiness_percent < SW_B6_Min_Execution_Readiness ||
           pb_readiness_percent < 50.0 ||
           tactical_base_ready < 44.0)
   {
      entry.entry_state = SW_ENTRY_STATE_BUILDING;
   }
   else if(entry.chase_risk_percent >= 75.0 || entry.timing_state == SW_ENTRY_TIMING_LATE_WINDOW)
   {
      entry.entry_state = SW_ENTRY_STATE_LATE;
   }
   else if(entry.execution_readiness_percent >= 78.0 &&
           entry.entry_clarity_percent >= 68.0 &&
           entry.confirmation_depth_percent >= 64.0 &&
           pb_precision_percent >= 60.0 &&
           pb_response_quality_percent >= 56.0 &&
           pb_safety_percent >= 52.0 &&
           entry.trigger_integrity_percent >= 48.0)
   {
      entry.entry_state = SW_ENTRY_STATE_MATURE;
   }
   else if(entry.trigger_integrity_percent < 35.0 &&
           entry.impulse_quality_percent < 30.0)
   {
      entry.entry_state = SW_ENTRY_STATE_BUILDING;
   }
   else
   {
      entry.entry_state = SW_ENTRY_STATE_READY;
   }

   const bool harmony_mismatch =
      ((pb_response_quality_percent >= 70.0) &&
       (pb_safety_percent < 35.0) &&
       (pb_degradation_risk_percent > 60.0)) ||
      ((tactical_base_ready < 30.0) &&
       (entry.confirmation_depth_percent < 35.0)) ||
      ((entry.fake_trigger_risk_percent > 60.0) &&
       (entry.liquidity_whipsaw_risk_percent > 60.0));

   if(harmony_mismatch)
   {
      entry.execution_readiness_percent =
         ClampPercent(MathMin(entry.execution_readiness_percent, 34.0));

      if(entry.early_entry_risk_percent >= 76.0 || pb_readiness_percent < 40.0)
         entry.timing_state = SW_ENTRY_TIMING_TOO_EARLY;
      else if(entry.tactical_alignment_percent < 42.0 || pb_precision_percent < 36.0)
         entry.timing_state = SW_ENTRY_TIMING_MISALIGNED;
      else
         entry.timing_state = SW_ENTRY_TIMING_EARLY_CONFIRMING;

      if(entry.entry_state == SW_ENTRY_STATE_READY ||
         entry.entry_state == SW_ENTRY_STATE_MATURE ||
         entry.entry_state == SW_ENTRY_STATE_LATE)
      {
         entry.entry_state = SW_ENTRY_STATE_BUILDING;
      }
   }

   // Blueprint prices
   double ref_ob_weight  = SW_B6_Reference_Blend_OB;
   double ref_fvg_weight = SW_B6_Reference_Blend_FVG;
   double ref_liq_weight = SW_B6_Reference_Blend_LIQ;

   if(pb_precision_percent >= 65.0)
   {
      ref_fvg_weight += 0.08;
      ref_ob_weight  += 0.05;
      ref_liq_weight -= 0.13;
   }

   if(pb_safety_percent >= 60.0)
   {
      ref_ob_weight  += 0.04;
      ref_fvg_weight += 0.02;
      ref_liq_weight -= 0.06;
   }

   if(pb_degradation_risk_percent >= 68.0)
   {
      ref_liq_weight += 0.08;
      ref_fvg_weight -= 0.04;
      ref_ob_weight  -= 0.04;
   }

   if(entry.entry_model == SW_ENTRY_MODEL_SWEEP_RECLAIM)
   {
      ref_liq_weight += 0.12;
      ref_ob_weight  -= 0.06;
      ref_fvg_weight -= 0.06;
   }
   else if(entry.entry_model == SW_ENTRY_MODEL_OB_MITIGATION)
   {
      ref_ob_weight  += 0.12;
      ref_fvg_weight -= 0.04;
      ref_liq_weight -= 0.08;
   }
   else if(entry.entry_model == SW_ENTRY_MODEL_RETEST_CONFIRMATION)
   {
      ref_fvg_weight += 0.10;
      ref_ob_weight  -= 0.02;
      ref_liq_weight -= 0.08;
   }
   else if(entry.entry_model == SW_ENTRY_MODEL_BREAKER_REJECTION)
   {
      ref_ob_weight  += 0.08;
      ref_fvg_weight -= 0.02;
      ref_liq_weight -= 0.06;
   }

   ref_ob_weight  = MathMax(0.0, ref_ob_weight);
   ref_fvg_weight = MathMax(0.0, ref_fvg_weight);
   ref_liq_weight = MathMax(0.0, ref_liq_weight);

   const double weight_sum = ref_ob_weight + ref_fvg_weight + ref_liq_weight;

   if(weight_sum > 0.0)
   {
      ref_ob_weight  /= weight_sum;
      ref_fvg_weight /= weight_sum;
      ref_liq_weight /= weight_sum;

      entry.preferred_reference_price =
         (entry.price_ob * ref_ob_weight) +
         (entry.price_fvg_mid * ref_fvg_weight) +
         (entry.price_liq_level * ref_liq_weight);
   }
   else
   {
      entry.preferred_reference_price =
         WeightedEntryReference(entry.price_ob, entry.price_fvg_mid, entry.price_liq_level);
   }

   if(entry.entry_model == SW_ENTRY_MODEL_CONTINUATION_BREAK)
   {
      entry.aggressive_entry_price   = entry.price_liq_level;
      entry.balanced_entry_price     = (entry.price_liq_level + entry.price_fvg_mid) * 0.50;
      entry.conservative_entry_price = entry.price_fvg_mid;
      entry.invalidation_reference_price = entry.price_ob;
   }
   else if(entry.entry_model == SW_ENTRY_MODEL_SWEEP_RECLAIM)
   {
      entry.aggressive_entry_price   = entry.price_liq_level;
      entry.balanced_entry_price     = entry.preferred_reference_price;
      entry.conservative_entry_price = entry.price_fvg_mid;
      entry.invalidation_reference_price = entry.price_liq_level;
   }
   else if(entry.entry_model == SW_ENTRY_MODEL_RETEST_CONFIRMATION)
   {
      entry.aggressive_entry_price   = entry.price_fvg_mid;
      entry.balanced_entry_price     = entry.preferred_reference_price;
      entry.conservative_entry_price = entry.price_ob;
      entry.invalidation_reference_price = entry.price_liq_level;
   }
   else if(entry.entry_model == SW_ENTRY_MODEL_BREAKER_REJECTION)
   {
      entry.aggressive_entry_price   = entry.price_ob;
      entry.balanced_entry_price     = entry.preferred_reference_price;
      entry.conservative_entry_price = entry.price_fvg_mid;
      entry.invalidation_reference_price = entry.price_liq_level;
   }
   else if(entry.entry_model == SW_ENTRY_MODEL_MICRO_CHOCH_REVERSAL)
   {
      entry.aggressive_entry_price   = entry.price_liq_level;
      entry.balanced_entry_price     = (entry.price_liq_level + entry.price_ob) * 0.50;
      entry.conservative_entry_price = entry.price_ob;
      entry.invalidation_reference_price = entry.price_fvg_mid;
   }
   else // SW_ENTRY_MODEL_OB_MITIGATION or fallback
   {
      entry.aggressive_entry_price   = entry.price_ob;
      entry.balanced_entry_price     = (entry.price_ob + entry.price_fvg_mid) * 0.50;
      entry.conservative_entry_price = entry.price_fvg_mid;
      entry.invalidation_reference_price = entry.price_liq_level;
   }

   // Pullback-aware entry refinement: prefer the most structurally aligned price
   // while avoiding overly aggressive levels when pullback support is weak.
   entry.pullback_selected_entry_price = entry.balanced_entry_price;

   if(entry.entry_model == SW_ENTRY_MODEL_SWEEP_RECLAIM ||
      entry.entry_model == SW_ENTRY_MODEL_RETEST_CONFIRMATION)
   {
      if(pb_precision_percent >= 58.0 && pb_safety_percent >= 52.0)
         entry.pullback_selected_entry_price = entry.preferred_reference_price;
      else if(pb_precision_percent < 44.0 || pb_safety_percent < 40.0)
         entry.pullback_selected_entry_price = entry.conservative_entry_price;
   }
   else if(entry.entry_model == SW_ENTRY_MODEL_CONTINUATION_BREAK)
   {
      if(pb_precision_percent >= 65.0 && pb_safety_percent >= 55.0)
         entry.pullback_selected_entry_price = entry.preferred_reference_price;
      else if(pb_precision_percent < 45.0 || pb_degradation_risk_percent >= 65.0)
         entry.pullback_selected_entry_price = entry.conservative_entry_price;
   }
   else if(entry.entry_model == SW_ENTRY_MODEL_BREAKER_REJECTION ||
           entry.entry_model == SW_ENTRY_MODEL_MICRO_CHOCH_REVERSAL)
   {
      if(pb_precision_percent < 48.0 || pb_response_quality_percent < 45.0)
         entry.pullback_selected_entry_price = entry.conservative_entry_price;
   }
   else if(entry.entry_model == SW_ENTRY_MODEL_OB_MITIGATION)
   {
      if(pb_precision_percent >= 50.0 && pb_readiness_percent >= 50.0)
         entry.pullback_selected_entry_price = entry.preferred_reference_price;
      else if(pb_precision_percent < 42.0 || pb_safety_percent < 42.0)
         entry.pullback_selected_entry_price = entry.conservative_entry_price;
   }

   if(entry.pullback_selected_entry_price > 0.0)
      entry.balanced_entry_price = entry.pullback_selected_entry_price;

   entry.entry_efficiency_percent =
      ClampPercent((entry.execution_readiness_percent * 0.34) +
                   (entry.timing_window_quality_percent * 0.16) +
                   (entry.retest_quality_percent * 0.14) +
                   (entry.impulse_quality_percent * 0.12) +
                   (entry.confirmation_depth_percent * 0.08) +
                   ((100.0 - entry.chase_risk_percent) * 0.08) +
                   ((100.0 - entry.early_entry_risk_percent) * 0.08));

   entry.blueprint_confidence_percent =
      ClampPercent((entry.execution_readiness_percent * 0.30) +
                   (entry.entry_clarity_percent * 0.22) +
                   (entry.model_fit_percent * 0.18) +
                   ((100.0 - entry.fake_trigger_risk_percent) * 0.12) +
                   ((100.0 - entry.liquidity_whipsaw_risk_percent) * 0.10) +
                   (pb_safety_percent * 0.08));

   if(harmony_mismatch)
   {
      entry.entry_efficiency_percent =
         ClampPercent(entry.entry_efficiency_percent - 6.0);

      entry.blueprint_confidence_percent =
         ClampPercent(entry.blueprint_confidence_percent - 8.0);
   }

   // Direction-aware invalidation sanitization
   const int dir = DirectionalSignFromZoneSide(entry.zone_side);

   double sanitized_invalidation =
      ResolveDirectionalInvalidationPrice(dir,
                                          entry.aggressive_entry_price,
                                          entry.balanced_entry_price,
                                          entry.conservative_entry_price,
                                          entry.invalidation_reference_price,
                                          entry.price_ob,
                                          entry.price_fvg_mid);

   if(sanitized_invalidation <= 0.0)
   {
      sanitized_invalidation =
         ResolveDirectionalInvalidationPrice(dir,
                                             entry.aggressive_entry_price,
                                             entry.balanced_entry_price,
                                             entry.conservative_entry_price,
                                             entry.price_liq_level,
                                             entry.price_ob,
                                             entry.price_fvg_mid);
   }

   entry.invalidation_reference_price = sanitized_invalidation;

   double selected_entry_price = 0.0;
   if(entry.balanced_entry_price > 0.0)
      selected_entry_price = entry.balanced_entry_price;
   else if(entry.aggressive_entry_price > 0.0)
      selected_entry_price = entry.aggressive_entry_price;
   else if(entry.conservative_entry_price > 0.0)
      selected_entry_price = entry.conservative_entry_price;

   if(!IsInvalidationSideValid(dir,
                               selected_entry_price,
                               entry.invalidation_reference_price))
   {
      entry.invalidation_reference_price = 0.0;

      if(entry.entry_state != SW_ENTRY_STATE_INVALID)
         entry.entry_state = SW_ENTRY_STATE_INVALID;

      if(entry.timing_state == SW_ENTRY_TIMING_UNDEFINED)
         entry.timing_state = SW_ENTRY_TIMING_MISALIGNED;
   }

   if(Inp_Debug_Bucket6_Pullback)
   {
      PrintFormat(
         "\n[B6 DEBUG]"
         "\n  RAW PB : comp=%.1f zone=%.1f rej=%.1f depth=%.1f clean=%.1f decay=%.1f target=%.1f post=%.1f inv=%.1f chop=%.1f"
         "\n  PB CMP : read=%.1f prec=%.1f resp=%.1f safe=%.1f degr=%.1f"
         "\n  TACTIC : trig=%.1f imp=%.1f recl=%.1f ret=%.1f rejq=%.1f time=%.1f conf=%.1f align=%.1f"
         "\n  READYX : tact=%.1f pb=%.1f"
         "\n  FIT    : cb=%.1f sr=%.1f rc=%.1f br=%.1f mr=%.1f ob=%.1f -> model=%d fit=%.1f"
         "\n  READY  : exec=%.1f clarity=%.1f"
         "\n  RISK   : early=%.1f chase=%.1f fake=%.1f retfail=%.1f whip=%.1f"
         "\n  FINAL  : timing=%d state=%d pref=%.5f aggr=%.5f bal=%.5f cons=%.5f inv=%.5f eff=%.1f conf=%.1f",
         pb_completion_percent,
         pb_zone_alignment_score,
         pb_rejection_strength_percent,
         pb_extreme_depth_risk_percent,
         pb_structure_cleanliness,
         pb_time_decay_score,
         pb_target_hit_score,
         pb_post_touch_displacement,
         pb_invalidity_proximity_pct,
         pb_internal_chop_score,

         pb_readiness_percent,
         pb_precision_percent,
         pb_response_quality_percent,
         pb_safety_percent,
         pb_degradation_risk_percent,

         entry.trigger_integrity_percent,
         entry.impulse_quality_percent,
         entry.reclaim_quality_percent,
         entry.retest_quality_percent,
         entry.rejection_quality_percent,
         entry.timing_window_quality_percent,
         entry.confirmation_depth_percent,
         entry.tactical_alignment_percent,

         tactical_base_ready,
         pullback_support_ready,

         fit_continuation_break,
         fit_sweep_reclaim,
         fit_retest_confirmation,
         fit_breaker_rejection,
         fit_micro_choch_reversal,
         fit_ob_mitigation,
         entry.entry_model,
         entry.model_fit_percent,

         entry.execution_readiness_percent,
         entry.entry_clarity_percent,

         entry.early_entry_risk_percent,
         entry.chase_risk_percent,
         entry.fake_trigger_risk_percent,
         entry.retest_failure_risk_percent,
         entry.liquidity_whipsaw_risk_percent,

         entry.timing_state,
         entry.entry_state,
         entry.preferred_reference_price,
         entry.aggressive_entry_price,
         entry.balanced_entry_price,
         entry.conservative_entry_price,
         entry.invalidation_reference_price,
         entry.entry_efficiency_percent,
         entry.blueprint_confidence_percent
      );

      bool suspicious_case = false;

      if(pb_precision_percent >= 72.0 && entry.retest_quality_percent < 42.0)
         suspicious_case = true;

      if(pb_response_quality_percent >= 72.0 && entry.rejection_quality_percent < 42.0)
         suspicious_case = true;

      if(pb_readiness_percent >= 72.0 && entry.execution_readiness_percent < 46.0)
         suspicious_case = true;

      if(pb_degradation_risk_percent >= 72.0 && entry.entry_state == SW_ENTRY_STATE_MATURE)
         suspicious_case = true;

      if(tactical_base_ready < 38.0 && entry.entry_state == SW_ENTRY_STATE_READY)
         suspicious_case = true;

      if(entry.invalidation_reference_price <= 0.0)
         suspicious_case = true;

      if(harmony_mismatch)
         suspicious_case = true;

      if(suspicious_case)
      {
         PrintFormat(
            "[B6 WARNING] harmony mismatch | model=%d state=%d timing=%d | pb(read=%.1f prec=%.1f resp=%.1f safe=%.1f degr=%.1f) | tact(base=%.1f retest=%.1f reject=%.1f conf=%.1f) | risk(fake=%.1f whip=%.1f) | inv=%.5f",
            entry.entry_model,
            entry.entry_state,
            entry.timing_state,
            pb_readiness_percent,
            pb_precision_percent,
            pb_response_quality_percent,
            pb_safety_percent,
            pb_degradation_risk_percent,
            tactical_base_ready,
            entry.retest_quality_percent,
            entry.rejection_quality_percent,
            entry.confirmation_depth_percent,
            entry.fake_trigger_risk_percent,
            entry.liquidity_whipsaw_risk_percent,
            entry.invalidation_reference_price
         );
      }
   }
}

//+------------------------------------------------------------------+
//| Swing landing / ICT synthesis types                              |
//+------------------------------------------------------------------+
#define SW_EXEC_MODEL_NONE               0
#define SW_EXEC_MODEL_CONTINUATION       1
#define SW_EXEC_MODEL_REVERSAL_AFTER_RAID 2

#define SW_TARGET_SIDE_NONE              0
#define SW_TARGET_SIDE_BUYSIDE           1
#define SW_TARGET_SIDE_SELLSIDE         -1


// --- setup lifecycle ---
#define SW_SETUP_STATE_INVALID      0
#define SW_SETUP_STATE_POTENTIAL    1
#define SW_SETUP_STATE_FORMING      2
#define SW_SETUP_STATE_MONITOR      3
#define SW_SETUP_STATE_READY        4
#define SW_SETUP_STATE_TRIGGERED    5
#define SW_SETUP_STATE_MISSED       6
#define SW_SETUP_STATE_EXPIRED      7

// --- setup archetype ---
#define SW_ARCHETYPE_NONE                          0
#define SW_ARCHETYPE_CONTINUATION_PULLBACK         1
#define SW_ARCHETYPE_CONTINUATION_IMBALANCE_RETEST 2
#define SW_ARCHETYPE_CONTINUATION_RECLAIM          3
#define SW_ARCHETYPE_REVERSAL_AFTER_SWEEP          4
#define SW_ARCHETYPE_REVERSAL_AFTER_DISPLACEMENT   5
#define SW_ARCHETYPE_ROTATION_FADE                 6
#define SW_ARCHETYPE_FAILED_AUCTION_FADE           7
#define SW_ARCHETYPE_UNCLEAR                       8

// Compatibility generic archetypes
#define SW_ARCHETYPE_CONTINUATION                  SW_ARCHETYPE_CONTINUATION_PULLBACK
#define SW_ARCHETYPE_REVERSAL                      SW_ARCHETYPE_REVERSAL_AFTER_SWEEP
#define SW_ARCHETYPE_ROTATIONAL                    SW_ARCHETYPE_ROTATION_FADE

// --- failure mode ---
#define SW_FAILURE_NONE                    0
#define SW_FAILURE_DIRECTION_CONFLICT      1
#define SW_FAILURE_WEAK_STRUCTURE          2
#define SW_FAILURE_WEAK_LIQUIDITY_EVENT    3
#define SW_FAILURE_WEAK_ZONE_QUALITY       4
#define SW_FAILURE_WEAK_ORDERFLOW          5
#define SW_FAILURE_WEAK_ENTRY_TRIGGER      6
#define SW_FAILURE_TARGET_TOO_CLOSE        7
#define SW_FAILURE_INVALIDATION_TOO_WIDE   8
#define SW_FAILURE_SESSION_HOSTILE         9
#define SW_FAILURE_LATE_ENTRY             10
#define SW_FAILURE_POST_SWEEP_EXHAUSTION  11
#define SW_FAILURE_AMBIGUOUS_ENVIRONMENT  12
#define SW_FAILURE_INVALIDATION_WRONG_SIDE  13
#define SW_FAILURE_NO_TRADE               14
#define SW_FAILURE_ENTRY_INVALID          SW_FAILURE_WEAK_ENTRY_TRIGGER

// --- no-trade reason bit flags ---
#define SW_REASON_NONE                    0
#define SW_REASON_CTX_MISSING             (1 << 0)
#define SW_REASON_PHASE_MISSING           (1 << 1)
#define SW_REASON_ZONE_MISSING            (1 << 2)
#define SW_REASON_LIQUIDITY_MISSING       (1 << 3)
#define SW_REASON_ORDERFLOW_MISSING       (1 << 4)
#define SW_REASON_ENTRY_MISSING           (1 << 5)
#define SW_REASON_DIRECTION_CONFLICT      (1 << 6)
#define SW_REASON_WEAK_BIAS               (1 << 7)
#define SW_REASON_WEAK_SWEEP              (1 << 8)
#define SW_REASON_WEAK_ZONE               (1 << 9)
#define SW_REASON_WEAK_ORDERFLOW          (1 << 10)
#define SW_REASON_WEAK_TRIGGER            (1 << 11)
#define SW_REASON_TARGET_UNCLEAR          (1 << 12)
#define SW_REASON_SESSION_FILTER          (1 << 13)
#define SW_REASON_PD_MODEL_UNCLEAR        (1 << 14)
#define SW_REASON_INVALIDATION_TOO_WIDE   (1 << 15)
#define SW_REASON_LATE_ENTRY              (1 << 16)
#define SW_REASON_AMBIGUOUS_ENVIRONMENT   (1 << 17)
#define SW_REASON_INVALIDATION_WRONG_SIDE  (1 << 18)



enum ENUM_SWING_ICT_DIRECTION
  {
   SWING_ICT_DIR_NONE = 0,
   SWING_ICT_DIR_BUY  = 1,
   SWING_ICT_DIR_SELL = -1
  };

struct SwingLanding
  {
   bool              ok_ctx;
   bool              ok_phase;
   bool              ok_zone;
   bool              ok_liquidity;
   bool              ok_orderflow;
   bool              ok_entry;

   Bucket1Context    ctx;
   Bucket2Phase      phase;
   Bucket3Zone       zone;
   Bucket4Liquidity  liquidity;
   Bucket5Orderflow  orderflow;
   Bucket6Entry      entry;
  };


struct SwingICTAnalysis
  {
   int    direction;

   MarketObservation observation;
   ScenarioState    scenario;
   PolicyDecision   policy;
   TradeExperience  learning_snapshot;
   int              state_machine_state;
   double           state_machine_confidence;
   string           state_machine_reason;

   double structural_score;
   double liquidity_score;
   double orderflow_score;
   double entry_score;
   double tactical_score;

   double conviction;
   double risk;
   double readiness;

   double liquidity_risk;
   double orderflow_risk;
   double entry_risk;
   double total_risk;

   double agreement_score;
   double conflict_score;

   bool   valid_setup;

   double entry_price;
   double aggressive_entry_price;
   double balanced_entry_price;
   double conservative_entry_price;
   double invalidation_reference_price;

   // V4.1 execution map
   double sl_price;
   double tp1_price;
   double tp2_price;
   double tp3_price;
   double rr_estimate;

   int    execution_model;   // 0 none, 1 continuation, 2 reversal_after_raid
   int    target_side;       // 0 unknown, 1 buyside draw, -1 sellside draw
   int    setup_state;       // 0 invalid, 1 monitor, 2 ready, 3 missed

   string scenario_label;
   string narrative_text;
   string execution_text;
   string no_trade_reason;
   int    setup_archetype;
int    failure_mode;
int    no_trade_flags;

double structural_confidence;
double liquidity_confidence;
double execution_confidence;
double timing_confidence;
double target_confidence;

double context_alignment_score;
double delivery_quality_score;
double timing_quality_score;
double target_quality_score;
double expected_path_cleanliness;

double narrative_stability_score;
double ambiguity_score;

   // Scenario hypothesis fields (populated by AnalyzeSICTScenarioHypothesis)
   string scenario_primary_label;
   string scenario_secondary_label;
   double scenario_primary_score;
   double scenario_secondary_score;
   double scenario_conflict_score;

   int    hypothesis_direction;            // 1 bullish, -1 bearish, 0 neutral
   double hypothesis_ambiguity_overlay;

int    target_valid;
int    invalidation_valid;

double first_objective_price;
double main_objective_price;
double stretch_objective_price;

double structural_invalidation_price;
double execution_invalidation_price;
double timing_invalidation_price;

string structure_narrative;
string liquidity_narrative;
string execution_narrative;
string target_narrative;
string risk_narrative;

string archetype_label;
string failure_label;
MarketContextContract  market_contract;
SwingScenarioCase      scenario_case;
SwingExecutionContract execution_contract;
SwingLessonSeed        lesson_seed;
SwingConflictReport    conflict_report;

  };

//====================================================================
// UNIT3 - Independent Swing / Scalp Architecture Scaffold
//====================================================================
// این بلوک برای مهاجرت تدریجی از مدل قدیمی به معماری جدید Unit 3 طراحی شده
// هدف: سوینگ و اسکالپ کاملاً مستقل از هم باشند؛ هم در تشخیص بازار، هم در تحلیل و هم در ساخت استراتژی.

struct SwingBeliefState
  {
   int    regime_id;
   int    structure_id;
   int    phase_id;
   int    liquidity_id;
   int    orderflow_id;
   int    valuation_id;

   double regime_confidence;
   double structure_confidence;
   double phase_confidence;
   double liquidity_confidence;
   double orderflow_confidence;
   double valuation_confidence;
   double ambiguity;
   double trap_risk;
   double delivery_quality;
   double context_quality;
  };

struct SwingScenarioState
  {
   int    scenario_id;
   int    direction;
   double probability;
   double confidence;
   bool   valid;
   string thesis;
   string invalidation;
  };

struct SwingDecision
  {
   string symbol;
   int    action;
   int    decision_mode;
   double confidence;
   double risk;
   double size_bias;
   double entry_price;
   double sl;
   double tp;
   double rr;
   int    scenario_id;
   int    setup_state;
   int    failure_mode;
   string reason;
   SwingBeliefState belief;
   SwingScenarioState scenario;
  };

struct ScalpBeliefState
  {
   int    micro_regime_id;
   int    structure_id;
   int    liquidity_id;
   int    orderflow_id;
   int    killzone_id;

   double micro_structure_strength;
   double displacement_strength;
   double sweep_reclaim_score;
   double imbalance_fill_speed;
   double volume_imbalance;
   double killzone_factor;
   double ambiguity;
   double trap_risk;
   double execution_quality;
  };

struct ScalpScenarioState
  {
   int    scenario_id;
   int    direction;
   double probability;
   double confidence;
   bool   valid;
   string thesis;
   string invalidation;
  };

struct ScalpDecision
  {
   string symbol;
   int    action;
   int    decision_mode;
   double confidence;
   double risk;
   double size_bias;
   double entry_price;
   double sl;
   double tp;
   double rr;
   int    scenario_id;
   int    setup_state;
   int    failure_mode;
   string reason;
   ScalpBeliefState belief;
   ScalpScenarioState scenario;
  };

struct Unit3DecisionBundle
  {
   SwingDecision swing;
   ScalpDecision scalp;
   bool          swing_enabled;
   bool          scalp_enabled;
   int           final_action;
   double        final_confidence;
   double        final_risk;
  };

int ResolveSwingLifecycle(const SwingBeliefState &state,
                           const SwingScenarioState &scenario,
                           const int action,
                           const double confidence,
                           const double risk)
  {
   if(!scenario.valid)
      return (state.ambiguity > 75.0 ? SW_SETUP_STATE_INVALID : SW_SETUP_STATE_MONITOR);

   if(action == PA_ENTER_LONG || action == PA_ENTER_SHORT)
      return SW_SETUP_STATE_TRIGGERED;

   if(confidence >= 0.80 && risk <= 45.0 && state.delivery_quality >= 70.0)
      return SW_SETUP_STATE_READY;

   if(confidence >= 0.65 && state.context_quality >= 55.0)
      return SW_SETUP_STATE_MONITOR;

   return SW_SETUP_STATE_FORMING;
  }

int ResolveScalpLifecycle(const ScalpBeliefState &state,
                           const ScalpScenarioState &scenario,
                           const int action,
                           const double confidence,
                           const double risk)
  {
   if(!scenario.valid)
      return (state.ambiguity > 80.0 ? SW_SETUP_STATE_INVALID : SW_SETUP_STATE_MONITOR);

   if(action == PA_ENTER_LONG || action == PA_ENTER_SHORT)
      return SW_SETUP_STATE_TRIGGERED;

   if(confidence >= 0.75 && risk <= 50.0 && state.execution_quality >= 70.0)
      return SW_SETUP_STATE_READY;

   if(confidence >= 0.60)
      return SW_SETUP_STATE_MONITOR;

   return SW_SETUP_STATE_FORMING;
  }

class CSwingStateEncoder
  {
public:
   void Encode(const FeaturesPayload &features,
               SwingBeliefState &out_state);
  };

class CSwingScenarioEngine
  {
public:
   bool ResolveScenario(const SwingBeliefState &state,
                        SwingScenarioState &out_scenario);
  };

class CSwingPolicyEngine
  {
public:
   bool BuildPolicy(const SwingBeliefState &state,
                    const SwingScenarioState &scenario,
                    SwingDecision &out_decision);
  };

class CSwingRiskGate
  {
public:
   bool ApplyRiskGate(const SwingDecision &in_decision,
                      SwingDecision &out_decision);
  };

class CSwingMemory
  {
public:
   void RecordOutcome(const SwingDecision &decision,
                      const TradeExperience &outcome);
  };

class CScalpStateEncoder
  {
public:
   void Encode(const FeaturesPayload &features,
               ScalpBeliefState &out_state);
  };

class CScalpScenarioEngine
  {
public:
   bool ResolveScenario(const ScalpBeliefState &state,
                        ScalpScenarioState &out_scenario);
  };

class CScalpPolicyEngine
  {
public:
   bool BuildPolicy(const ScalpBeliefState &state,
                    const ScalpScenarioState &scenario,
                    ScalpDecision &out_decision);
  };

class CScalpRiskGate
  {
public:
   bool ApplyRiskGate(const ScalpDecision &in_decision,
                      ScalpDecision &out_decision);
  };

class CScalpMemory
  {
public:
   void RecordOutcome(const ScalpDecision &decision,
                      const TradeExperience &outcome);
  };

class CUnit3Coordinator
  {
public:
   bool RunSwingPath(const FeaturesPayload &features,
                     SwingDecision &out_decision);
   bool RunScalpPath(const FeaturesPayload &features,
                     ScalpDecision &out_decision);
   bool ComposeFinalDecision(const SwingDecision &swing,
                             const ScalpDecision &scalp,
                             Unit3DecisionBundle &out_bundle);
  };

// --- Implementations scaffold (stubbed for gradual migration)
void CSwingStateEncoder::Encode(const FeaturesPayload &features,
                                SwingBeliefState &out_state)
  {
   ZeroMemory(out_state);

   double structure_bias = features.ict_daily_bias_dir;
   double structure_strength = MathMin(100.0, (features.ict_bos_strength * 0.55) + (features.ict_mss_momentum * 0.45));
   double phase_strength = MathMin(100.0, (features.lance_candle_progression * 18.0) + (features.lance_complex_pullback_pct * 0.35));
   double liquidity_strength = MathMin(100.0, (features.ict_ob_volume_ratio * 8.0) + (features.ict_liquidity_pool_distance * 0.25) + (features.ict_turtle_soup_vol * 6.0));
   double orderflow_strength = MathMin(100.0, (features.ict_displacement_strength * 35.0) + (features.ict_liquidity_sweep_reclaim_score * 30.0));
   double valuation_strength = MathMin(100.0, MathAbs(features.ict_premium_discount_zone - 50.0) * 1.2);

   out_state.regime_id = (features.regime_tci > 1.2 ? 2 : (features.regime_rbp > 2.0 ? 1 : 0));
   out_state.structure_id = (structure_bias > 0.0 ? 1 : (structure_bias < 0.0 ? -1 : 0));
   out_state.phase_id = (features.lance_h1_stop_hunt_fbo ? 2 : (features.lance_complex_pullback_pct > 60.0 ? 1 : 0));
   out_state.liquidity_id = (features.ict_turtle_soup_vol > 0.0 ? 2 : (liquidity_strength > 70.0 ? 1 : 0));
   out_state.orderflow_id = (orderflow_strength > 80.0 ? 2 : (orderflow_strength > 45.0 ? 1 : 0));
   out_state.valuation_id = (features.ict_premium_discount_zone > 60.0 ? 1 : (features.ict_premium_discount_zone < 40.0 ? -1 : 0));

   out_state.regime_confidence = MathMin(100.0, (features.regime_trf * 12.0) + (features.regime_tci * 15.0));
   out_state.structure_confidence = MathMin(100.0, MathAbs(structure_bias) * 35.0 + structure_strength * 0.35);
   out_state.phase_confidence = MathMin(100.0, phase_strength);
   out_state.liquidity_confidence = MathMin(100.0, liquidity_strength);
   out_state.orderflow_confidence = MathMin(100.0, orderflow_strength);
   out_state.valuation_confidence = MathMin(100.0, valuation_strength);

   out_state.trap_risk = MathMax(0.0, MathMin(100.0,
      (features.ict_turtle_soup_vol * 12.0) +
      (features.lance_h1_stop_hunt_fbo ? 20.0 : 0.0) +
      (features.pullback_invalidity_proximity_percent > 70.0 ? 10.0 : 0.0)));

   out_state.delivery_quality = MathMax(0.0, MathMin(100.0,
      (out_state.liquidity_confidence * 0.45) +
      (out_state.orderflow_confidence * 0.55)));

   out_state.context_quality = MathMax(0.0, MathMin(100.0,
      (out_state.structure_confidence * 0.35) +
      (out_state.phase_confidence * 0.30) +
      (out_state.regime_confidence * 0.35)));

   double average_conf = (out_state.structure_confidence + out_state.phase_confidence + out_state.liquidity_confidence + out_state.orderflow_confidence + out_state.valuation_confidence) / 5.0;
   out_state.ambiguity = MathMax(0.0, 100.0 - average_conf);
  }

bool CSwingScenarioEngine::ResolveScenario(const SwingBeliefState &state,
                                            SwingScenarioState &out_scenario)
  {
   ZeroMemory(out_scenario);

   bool continuation_bias = (state.structure_id > 0 && state.context_quality > 55.0 && state.delivery_quality > 60.0);
   bool bearish_bias = (state.structure_id < 0 && state.context_quality > 55.0 && state.delivery_quality > 60.0);
   bool reversal_bias = (state.trap_risk > 45.0 && state.delivery_quality > 50.0 && state.context_quality > 50.0);
   bool rotation_bias = (state.ambiguity > 50.0 || state.context_quality < 45.0);
   bool failed_auction = (state.trap_risk > 65.0 && state.delivery_quality < 55.0);

   if(failed_auction)
     {
      out_scenario.scenario_id = 3;
      out_scenario.direction = (state.structure_id > 0 ? -1 : 1);
      out_scenario.probability = 0.70;
      out_scenario.confidence = 0.70;
      out_scenario.valid = false;
      out_scenario.thesis = "failed auction / trap environment";
      out_scenario.invalidation = "delivery improves or structure reclaims";
      return true;
     }

   if(continuation_bias)
     {
      out_scenario.scenario_id = 1;
      out_scenario.direction = 1;
      out_scenario.probability = 0.82;
      out_scenario.confidence = 0.82;
      out_scenario.valid = true;
      out_scenario.thesis = "bullish continuation with delivery";
      out_scenario.invalidation = "structure breaks or trap risk rises";
      return true;
     }

   if(bearish_bias)
     {
      out_scenario.scenario_id = 2;
      out_scenario.direction = -1;
      out_scenario.probability = 0.82;
      out_scenario.confidence = 0.82;
      out_scenario.valid = true;
      out_scenario.thesis = "bearish continuation with delivery";
      out_scenario.invalidation = "structure breaks or trap risk rises";
      return true;
     }

   if(reversal_bias)
     {
      out_scenario.scenario_id = 4;
      out_scenario.direction = (state.structure_id > 0 ? -1 : 1);
      out_scenario.probability = 0.68;
      out_scenario.confidence = 0.68;
      out_scenario.valid = true;
      out_scenario.thesis = "reversal after sweep / raid-like liquidity";
      out_scenario.invalidation = "reclaim fails or delivery collapses";
      return true;
     }

   if(rotation_bias)
     {
      out_scenario.scenario_id = 5;
      out_scenario.direction = (state.structure_id > 0 ? 1 : (state.structure_id < 0 ? -1 : 0));
      out_scenario.probability = 0.55;
      out_scenario.confidence = 0.42;
      out_scenario.valid = true;
      out_scenario.thesis = "soft swing monitor bias from ambiguous context";
      out_scenario.invalidation = "context and delivery need to align";
      return true;
     }

   if(state.structure_id != 0 && state.context_quality >= 40.0)
     {
      out_scenario.scenario_id = 6;
      out_scenario.direction = (state.structure_id > 0 ? 1 : -1);
      out_scenario.probability = 0.48;
      out_scenario.confidence = 0.38;
      out_scenario.valid = true;
      out_scenario.thesis = "soft swing bias from state structure";
      out_scenario.invalidation = "needs better confirmation";
      return true;
     }

   out_scenario.scenario_id = 6;
   out_scenario.direction = 0;
   out_scenario.probability = 0.40;
   out_scenario.confidence = 0.40;
   out_scenario.valid = false;
   out_scenario.thesis = "no clean swing edge";
   out_scenario.invalidation = "needs better confirmation";
   return true;
  }

bool CSwingPolicyEngine::BuildPolicy(const SwingBeliefState &state,
                                     const SwingScenarioState &scenario,
                                     SwingDecision &out_decision)
  {
   ZeroMemory(out_decision);

   out_decision.belief = state;
   out_decision.scenario = scenario;
   out_decision.decision_mode = 1;
   out_decision.action = PA_WAIT;
   out_decision.confidence = scenario.confidence;
   out_decision.risk = 100.0;
   out_decision.size_bias = 0.0;
   out_decision.scenario_id = scenario.scenario_id;
   out_decision.setup_state = SW_SETUP_STATE_INVALID;
   out_decision.failure_mode = SW_FAILURE_AMBIGUOUS_ENVIRONMENT;
   out_decision.reason = scenario.thesis;

   if(!scenario.valid)
      return true;

   double entry_ref = 0.0;
   if(state.context_quality > 35.0)
      entry_ref = MathMax(0.25, (state.context_quality / 100.0) * 0.60 + (state.delivery_quality / 100.0) * 0.40);
   if(scenario.confidence >= 0.35)
      entry_ref = MathMax(entry_ref, 0.30);

   if(scenario.direction > 0)
      out_decision.action = PA_PREPARE_BUY;
   else if(scenario.direction < 0)
      out_decision.action = PA_PREPARE_SELL;
   else
      out_decision.action = PA_WAIT;

   if(out_decision.action != PA_WAIT && entry_ref >= 0.25)
     {
      out_decision.confidence = MathMax(0.0, MathMin(1.0, scenario.confidence * 0.95 + (state.context_quality / 100.0) * 0.05));
      out_decision.risk = MathMax(0.0, MathMin(100.0, state.trap_risk * 0.55 + (100.0 - state.delivery_quality) * 0.45));
      out_decision.size_bias = MathMax(0.0, MathMin(1.0, scenario.confidence * 0.85));
      out_decision.setup_state = ResolveSwingLifecycle(state, scenario, out_decision.action, out_decision.confidence, out_decision.risk);
      out_decision.failure_mode = SW_FAILURE_NONE;
     }
   else
     {
      out_decision.confidence = 0.0;
      out_decision.risk = 100.0;
      out_decision.size_bias = 0.0;
      out_decision.setup_state = ResolveSwingLifecycle(state, scenario, out_decision.action, 0.0, 100.0);
      out_decision.failure_mode = SW_FAILURE_AMBIGUOUS_ENVIRONMENT;
     }

   out_decision.entry_price = 0.0;
   out_decision.sl = 0.0;
   out_decision.tp = 0.0;
   out_decision.rr = 0.0;

   if(out_decision.action == PA_PREPARE_BUY)
     {
      out_decision.entry_price = 0.0;
      out_decision.sl = 0.0;
      out_decision.tp = 0.0;
      out_decision.rr = 0.0;
     }
   else if(out_decision.action == PA_PREPARE_SELL)
     {
      out_decision.entry_price = 0.0;
      out_decision.sl = 0.0;
      out_decision.tp = 0.0;
      out_decision.rr = 0.0;
     }

   return true;
  }

bool CSwingRiskGate::ApplyRiskGate(const SwingDecision &in_decision,
                                   SwingDecision &out_decision)
  {
   out_decision = in_decision;
   if(out_decision.confidence < 0.30)
      {
       out_decision.action = PA_WAIT;
       out_decision.confidence = 0.0;
       out_decision.risk = 100.0;
       out_decision.size_bias = 0.0;
      }
   return true;
  }

void CSwingMemory::RecordOutcome(const SwingDecision &decision,
                                 const TradeExperience &outcome)
  {
   // placeholder for future learning buffer
  }

void CScalpStateEncoder::Encode(const FeaturesPayload &features,
                                 ScalpBeliefState &out_state)
  {
   ZeroMemory(out_state);

   out_state.micro_regime_id = (features.regime_tci > 1.2 ? 2 : (features.regime_rbp > 2.0 ? 1 : 0));
   out_state.structure_id = (features.ict_micro_structure_break_strength > 0.35 ? 1 : 0);
   out_state.liquidity_id = (features.ict_liquidity_sweep_reclaim_score > 0.30 ? 2 : (features.ict_displacement_strength > 0.30 ? 1 : 0));
   out_state.orderflow_id = (features.scalp_orderflow_delta_spike > 0.0 ? 2 : 0);
   out_state.killzone_id = (features.scalp_killzone_factor > 1.0 ? 1 : 0);

   out_state.micro_structure_strength = MathMin(1.0, features.ict_micro_structure_break_strength);
   out_state.displacement_strength = MathMin(1.0, features.ict_displacement_strength);
   out_state.sweep_reclaim_score = MathMin(1.0, features.ict_liquidity_sweep_reclaim_score);
   out_state.imbalance_fill_speed = MathMin(1.0, features.scalp_imbalance_fill_speed / 100.0);
   out_state.volume_imbalance = MathMin(1.0, features.scalp_volume_imbalance_ratio / 100.0);
   out_state.killzone_factor = MathMin(2.0, MathMax(0.0, features.scalp_killzone_factor));

   double micro_score = (out_state.micro_structure_strength * 0.35) + (out_state.displacement_strength * 0.25) + (out_state.sweep_reclaim_score * 0.20) + (out_state.imbalance_fill_speed * 0.20);
   double trap_score = (features.scalp_micro_ob_mitigation * 0.40) + (features.scalp_equal_high_low_pressure * 0.20) + (features.scalp_breaker_block_rejection * 0.20);

   out_state.ambiguity = MathMax(0.0, 100.0 - (micro_score * 100.0));
   out_state.trap_risk = MathMax(0.0, MathMin(100.0, trap_score * 100.0));
   out_state.execution_quality = MathMax(0.0, MathMin(100.0, (micro_score * 100.0) + (out_state.killzone_factor > 1.0 ? 8.0 : 0.0)));
  }

bool CScalpScenarioEngine::ResolveScenario(const ScalpBeliefState &state,
                                            ScalpScenarioState &out_scenario)
  {
   ZeroMemory(out_scenario);

   bool strong_micro = (state.execution_quality > 70.0 && state.micro_structure_strength > 0.35 && state.displacement_strength > 0.30);
   bool trap_zone = (state.trap_risk > 60.0 && state.killzone_factor > 0.8);
   bool absorption = (state.volume_imbalance > 0.55 && state.sweep_reclaim_score > 0.35);

   if(strong_micro)
     {
      out_scenario.scenario_id = 10;
      out_scenario.direction = (state.orderflow_id > 1 ? 1 : -1);
      out_scenario.probability = 0.78;
      out_scenario.confidence = 0.78;
      out_scenario.valid = true;
      out_scenario.thesis = "micro trend continuation with displacement";
      out_scenario.invalidation = "micro structure loses strength";
      return true;
     }

   if(trap_zone)
     {
      out_scenario.scenario_id = 11;
      out_scenario.direction = 0;
      out_scenario.probability = 0.70;
      out_scenario.confidence = 0.70;
      out_scenario.valid = false;
      out_scenario.thesis = "stop-hunt / trap zone";
      out_scenario.invalidation = "wait until micro structure stabilizes";
      return true;
     }

   if(absorption)
     {
      out_scenario.scenario_id = 12;
      out_scenario.direction = (state.orderflow_id > 1 ? 1 : -1);
      out_scenario.probability = 0.62;
      out_scenario.confidence = 0.62;
      out_scenario.valid = true;
      out_scenario.thesis = "micro absorption / range fade";
      out_scenario.invalidation = "imbalance fails to resolve";
      return true;
     }

   if((state.structure_id != 0 || state.orderflow_id != 0) && state.execution_quality >= 35.0)
     {
      out_scenario.scenario_id = 13;
      out_scenario.direction = (state.orderflow_id > 1 ? 1 : -1);
      out_scenario.probability = 0.45;
      out_scenario.confidence = 0.36;
      out_scenario.valid = true;
      out_scenario.thesis = "soft scalp bias from micro state";
      out_scenario.invalidation = "wait for better micro confirmation";
      return true;
     }

   out_scenario.scenario_id = 13;
   out_scenario.direction = 0;
   out_scenario.probability = 0.35;
   out_scenario.confidence = 0.35;
   out_scenario.valid = false;
   out_scenario.thesis = "no clean scalp edge";
   out_scenario.invalidation = "wait for better micro confirmation";
   return true;
  }

bool CScalpPolicyEngine::BuildPolicy(const ScalpBeliefState &state,
                                     const ScalpScenarioState &scenario,
                                     ScalpDecision &out_decision)
  {
   ZeroMemory(out_decision);

   out_decision.belief = state;
   out_decision.scenario = scenario;
   out_decision.decision_mode = 2;
   out_decision.action = PA_WAIT;
   out_decision.confidence = scenario.confidence;
   out_decision.risk = 100.0;
   out_decision.size_bias = 0.0;
   out_decision.scenario_id = scenario.scenario_id;
   out_decision.setup_state = SW_SETUP_STATE_INVALID;
   out_decision.failure_mode = SW_FAILURE_AMBIGUOUS_ENVIRONMENT;
   out_decision.reason = scenario.thesis;

   if(!scenario.valid)
      return true;

   if(scenario.direction > 0)
      out_decision.action = PA_PREPARE_BUY;
   else if(scenario.direction < 0)
      out_decision.action = PA_PREPARE_SELL;
   else
      out_decision.action = PA_WAIT;

   if(out_decision.action != PA_WAIT)
     {
      out_decision.confidence = MathMax(0.0, MathMin(1.0, scenario.confidence * 0.95 + (state.execution_quality / 100.0) * 0.05));
      out_decision.risk = MathMax(0.0, MathMin(100.0, state.trap_risk * 0.65 + (100.0 - state.execution_quality) * 0.35));
      out_decision.size_bias = MathMax(0.0, MathMin(1.0, scenario.confidence * 0.8));
      out_decision.setup_state = ResolveScalpLifecycle(state, scenario, out_decision.action, out_decision.confidence, out_decision.risk);
      out_decision.failure_mode = SW_FAILURE_NONE;
     }
   else
     {
      out_decision.confidence = 0.0;
      out_decision.risk = 100.0;
      out_decision.size_bias = 0.0;
      out_decision.setup_state = ResolveScalpLifecycle(state, scenario, out_decision.action, 0.0, 100.0);
      out_decision.failure_mode = SW_FAILURE_AMBIGUOUS_ENVIRONMENT;
     }

   out_decision.entry_price = 0.0;
   out_decision.sl = 0.0;
   out_decision.tp = 0.0;
   out_decision.rr = 0.0;

   return true;
  }

bool CScalpRiskGate::ApplyRiskGate(const ScalpDecision &in_decision,
                                   ScalpDecision &out_decision)
  {
   out_decision = in_decision;
   if(out_decision.confidence < 0.30)
      {
       out_decision.action = PA_WAIT;
       out_decision.confidence = 0.0;
       out_decision.risk = 100.0;
       out_decision.size_bias = 0.0;
      }
   return true;
  }

void CScalpMemory::RecordOutcome(const ScalpDecision &decision,
                                 const TradeExperience &outcome)
  {
   // placeholder for future learning buffer
  }

bool CUnit3Coordinator::RunSwingPath(const FeaturesPayload &features,
                                      SwingDecision &out_decision)
  {
   static datetime last_swing_log_time = 0;

   CAIReadyStrategy strategy_engine;
   SwingICTAnalysis analysis;
   ZeroMemory(out_decision);

   out_decision.symbol = features.symbol;
   out_decision.action = PA_WAIT;
   out_decision.decision_mode = 1;
   out_decision.confidence = 0.0;
   out_decision.risk = 100.0;
   out_decision.size_bias = 0.0;
   out_decision.scenario_id = SWS_NONE;
   out_decision.setup_state = SW_SETUP_STATE_INVALID;
   out_decision.failure_mode = SW_FAILURE_AMBIGUOUS_ENVIRONMENT;
   out_decision.reason = "ict_analysis_pending";

   if(!strategy_engine.RunProfessionalSwingICT(features, analysis))
      return false;

   out_decision.symbol = features.symbol;
   out_decision.action = analysis.policy.action;
   out_decision.confidence = Clamp01(MathMax(analysis.policy.confidence,
                                             analysis.conviction / 100.0));
   out_decision.risk = Clamp01(MathMax(analysis.total_risk / 100.0,
                                        1.0 - out_decision.confidence)) * 100.0;
   out_decision.size_bias = Clamp01(analysis.target_confidence / 100.0);

   bool has_directional_signal = (analysis.direction != 0 &&
                                  (analysis.setup_state >= SW_SETUP_STATE_POTENTIAL ||
                                   analysis.setup_state == SW_SETUP_STATE_READY ||
                                   analysis.setup_state == SW_SETUP_STATE_TRIGGERED ||
                                   analysis.setup_state == SW_SETUP_STATE_MONITOR ||
                                   analysis.setup_state == SW_SETUP_STATE_FORMING));

   if(out_decision.action == PA_WAIT && has_directional_signal)
   {
      out_decision.action = (analysis.direction > 0 ? PA_PREPARE_BUY : PA_PREPARE_SELL);
      out_decision.confidence = MathMax(out_decision.confidence, 0.30);
      out_decision.risk = MathMin(out_decision.risk, 75.0);
   }
   out_decision.entry_price = analysis.entry_price;
   out_decision.sl = analysis.sl_price;
   out_decision.tp = analysis.tp1_price;
   out_decision.rr = analysis.rr_estimate;
   out_decision.scenario_id = analysis.scenario.scenario_id;
   out_decision.setup_state = analysis.setup_state;
   out_decision.failure_mode = analysis.failure_mode;
   out_decision.reason = (StringLen(analysis.scenario_label) > 0 ? analysis.scenario_label : analysis.no_trade_reason);

   out_decision.belief.regime_id = (analysis.observation.regime_state == MRS_TREND ? 2 :
                                    (analysis.observation.regime_state == MRS_RANGE ? 1 :
                                     (analysis.observation.regime_state == MRS_STOP_HUNT ? 3 : 0)));
   out_decision.belief.structure_id = analysis.observation.structure_state;
   out_decision.belief.phase_id = analysis.observation.phase_state;
   out_decision.belief.liquidity_id = analysis.observation.liquidity_state;
   out_decision.belief.orderflow_id = analysis.observation.orderflow_state;
   out_decision.belief.valuation_id = analysis.observation.valuation_state;
   out_decision.belief.regime_confidence = analysis.observation.regime_confidence;
   out_decision.belief.structure_confidence = analysis.structural_confidence;
   out_decision.belief.phase_confidence = analysis.timing_confidence;
   out_decision.belief.liquidity_confidence = analysis.liquidity_confidence;
   out_decision.belief.orderflow_confidence = analysis.execution_confidence;
   out_decision.belief.valuation_confidence = analysis.target_confidence;
   out_decision.belief.ambiguity = analysis.ambiguity_score;
   out_decision.belief.trap_risk = analysis.total_risk;
   out_decision.belief.delivery_quality = analysis.delivery_quality_score;
   out_decision.belief.context_quality = analysis.context_alignment_score;

   out_decision.scenario.scenario_id = analysis.scenario.scenario_id;
   out_decision.scenario.direction = analysis.scenario.direction;
   out_decision.scenario.probability = analysis.scenario.confidence;
   out_decision.scenario.confidence = analysis.scenario.confidence;
   out_decision.scenario.valid = analysis.scenario.valid;
   out_decision.scenario.thesis = analysis.scenario.thesis;
   out_decision.scenario.invalidation = analysis.scenario.invalidation;

   bool action_is_trade = (out_decision.action == PA_PREPARE_BUY ||
                           out_decision.action == PA_PREPARE_SELL ||
                           out_decision.action == PA_ENTER_LONG ||
                           out_decision.action == PA_ENTER_SHORT);

   bool should_emit_prepare = (action_is_trade && has_directional_signal);

   if(should_emit_prepare)
   {
      out_decision.failure_mode = SW_FAILURE_NONE;
   }
   else
   {
      out_decision.action = PA_WAIT;
      out_decision.confidence = 0.0;
      out_decision.risk = 100.0;
      out_decision.size_bias = 0.0;
      out_decision.setup_state = SW_SETUP_STATE_INVALID;
      out_decision.failure_mode = SW_FAILURE_NO_TRADE;
      out_decision.reason = (StringLen(analysis.no_trade_reason) > 0 ? analysis.no_trade_reason : "ict_analysis_rejected");
   }

   if(LOG_Enable_Swing_Logs && GEN_Enable_Logging &&
      TimeCurrent() - last_swing_log_time >= LOG_Swing_Interval_Sec)
     {
      last_swing_log_time = TimeCurrent();
      Print("📈 [UNIT3-SWING] symbol=", features.symbol,
            " action=", IntegerToString(out_decision.action),
            " direction=", IntegerToString((out_decision.action == PA_PREPARE_BUY || out_decision.action == PA_ENTER_LONG ? 1 : (out_decision.action == PA_PREPARE_SELL || out_decision.action == PA_ENTER_SHORT ? -1 : 0))),
            " confidence=", DoubleToString(out_decision.confidence, 2),
            " risk=", DoubleToString(out_decision.risk, 2),
            " setup_state=", IntegerToString(out_decision.setup_state),
            " scenario_id=", IntegerToString(out_decision.scenario_id),
            " reason=", out_decision.reason);
     }

   return true;
  }

bool CUnit3Coordinator::RunScalpPath(const FeaturesPayload &features,
                                      ScalpDecision &out_decision)
  {
   CScalpStateEncoder encoder;
   CScalpScenarioEngine scenario_engine;
   CScalpPolicyEngine policy_engine;
   CScalpRiskGate risk_gate;

   ScalpBeliefState belief;
   ScalpScenarioState scenario;
   ScalpDecision decision;

   encoder.Encode(features, belief);
   if(!scenario_engine.ResolveScenario(belief, scenario))
      return false;
   if(!policy_engine.BuildPolicy(belief, scenario, decision))
      return false;
   if(!risk_gate.ApplyRiskGate(decision, decision))
      return false;

   out_decision = decision;

   static datetime last_scalp_log_time = 0;
   if(LOG_Enable_Scalp_Logs && GEN_Enable_Logging &&
      TimeCurrent() - last_scalp_log_time >= LOG_Scalp_Interval_Sec)
     {
      last_scalp_log_time = TimeCurrent();
      Print("📉 [UNIT3-SCALP] symbol=", features.symbol,
            " action=", IntegerToString(decision.action),
            " direction=", IntegerToString((decision.action == PA_PREPARE_BUY || decision.action == PA_ENTER_LONG ? 1 : (decision.action == PA_PREPARE_SELL || decision.action == PA_ENTER_SHORT ? -1 : 0))),
            " confidence=", DoubleToString(decision.confidence, 2),
            " risk=", DoubleToString(decision.risk, 2),
            " setup_state=", IntegerToString(decision.setup_state),
            " scenario_id=", IntegerToString(decision.scenario_id),
            " reason=", decision.reason);
     }

   return true;
  }

bool CUnit3Coordinator::ComposeFinalDecision(const SwingDecision &swing,
                                             const ScalpDecision &scalp,
                                             Unit3DecisionBundle &out_bundle)
  {
   ZeroMemory(out_bundle);

   out_bundle.swing = swing;
   out_bundle.scalp = scalp;

   bool swing_actionable = (swing.action == PA_PREPARE_BUY || swing.action == PA_PREPARE_SELL ||
                            swing.action == PA_ENTER_LONG || swing.action == PA_ENTER_SHORT);
   bool scalp_actionable = (scalp.action == PA_PREPARE_BUY || scalp.action == PA_PREPARE_SELL ||
                            scalp.action == PA_ENTER_LONG || scalp.action == PA_ENTER_SHORT);

   bool swing_tradeable = (swing_actionable && swing.confidence >= 0.30 &&
                           (swing.setup_state >= SW_SETUP_STATE_FORMING || swing.setup_state == SW_SETUP_STATE_POTENTIAL));
   bool scalp_tradeable = (scalp_actionable && scalp.confidence >= 0.30 &&
                           (scalp.setup_state >= SW_SETUP_STATE_FORMING || scalp.setup_state == SW_SETUP_STATE_POTENTIAL));

   out_bundle.swing_enabled = swing_tradeable;
   out_bundle.scalp_enabled = scalp_tradeable;

   bool swing_buy = (swing.action == PA_PREPARE_BUY || swing.action == PA_ENTER_LONG);
   bool swing_sell = (swing.action == PA_PREPARE_SELL || swing.action == PA_ENTER_SHORT);
   bool scalp_buy = (scalp.action == PA_PREPARE_BUY || scalp.action == PA_ENTER_LONG);
   bool scalp_sell = (scalp.action == PA_PREPARE_SELL || scalp.action == PA_ENTER_SHORT);

   int final_direction = 0;
   double final_confidence = 0.0;
   double final_risk = 100.0;

   if(swing_tradeable && scalp_tradeable)
     {
      if(swing_buy && !scalp_sell)
        {
         final_direction = 1;
         final_confidence = MathMax(swing.confidence, scalp.confidence);
         final_risk = MathMin(swing.risk, scalp.risk);
        }
      else if(swing_sell && !scalp_buy)
        {
         final_direction = -1;
         final_confidence = MathMax(swing.confidence, scalp.confidence);
         final_risk = MathMin(swing.risk, scalp.risk);
        }
      else if(scalp_buy && !swing_sell)
        {
         final_direction = 1;
         final_confidence = MathMax(swing.confidence, scalp.confidence);
         final_risk = MathMin(swing.risk, scalp.risk);
        }
      else if(scalp_sell && !swing_buy)
        {
         final_direction = -1;
         final_confidence = MathMax(swing.confidence, scalp.confidence);
         final_risk = MathMin(swing.risk, scalp.risk);
        }
      else
        {
         final_direction = 0;
         final_confidence = MathMax(swing.confidence, scalp.confidence) * 0.8;
         final_risk = MathMax(swing.risk, scalp.risk);
        }
     }
   else if(swing_tradeable || swing_actionable)
     {
      final_direction = (swing_buy ? 1 : (swing_sell ? -1 : 0));
      final_confidence = swing.confidence;
      final_risk = swing.risk;
     }
   else if(scalp_tradeable || scalp_actionable)
     {
      final_direction = (scalp_buy ? 1 : (scalp_sell ? -1 : 0));
      final_confidence = scalp.confidence;
      final_risk = scalp.risk;
     }

   if(final_direction > 0)
      out_bundle.final_action = PA_PREPARE_BUY;
   else if(final_direction < 0)
      out_bundle.final_action = PA_PREPARE_SELL;
   else
      out_bundle.final_action = PA_WAIT;

   out_bundle.final_confidence = final_confidence;
   out_bundle.final_risk = final_risk;
   return true;
  }

//====================================================================
// UNIT3 - Strategy Engine (AI Ready)
//====================================================================
static SwingStateMachine g_swing_state_machine;
static SwingExperienceMemory g_swing_experience_memory;

double Clamp01(double v)
  {
   if(v < 0.0)
      return 0.0;
   if(v > 1.0)
      return 1.0;
   return v;
  }

int TransitionSwingStateMachine(const int current_state,
                                const int action,
                                const ScenarioState &scenario,
                                const MarketObservation &obs,
                                const SwingExperienceMemory &memory,
                                double &out_confidence,
                                string &out_reason)
  {
   int next_state = current_state;
   out_confidence = 0.0;
   out_reason = "";

   const bool strong_context = (obs.structure_confidence >= 60.0 && obs.liquidity_confidence >= 55.0 && obs.orderflow_confidence >= 55.0);
   const bool ambiguous = (!scenario.valid || scenario.scenario_id == SWS_UNCLEAR || scenario.scenario_id == SWS_ROTATION || scenario.confidence < 0.45);

   if(action == PA_ENTER_LONG || action == PA_ENTER_SHORT)
      next_state = SW_SM_STATE_TRIGGERED;
   else if(action == PA_PREPARE_BUY || action == PA_PREPARE_SELL)
      next_state = (strong_context && scenario.confidence >= 0.65 ? SW_SM_STATE_READY : SW_SM_STATE_MONITOR);
   else if(action == PA_MONITOR)
      next_state = SW_SM_STATE_MONITOR;
   else if(ambiguous)
      next_state = SW_SM_STATE_REJECTED;
   else if(obs.regime_state == MRS_UNKNOWN || obs.structure_state == ST_UNKNOWN)
      next_state = SW_SM_STATE_FORMING;
   else
      next_state = SW_SM_STATE_FORMING;

   if(memory.count > 0)
     {
      double rate = memory.GetSuccessRateForState(obs.regime_state, obs.structure_state, scenario.scenario_id, action);
      if(rate > 0.65)
         out_confidence = 0.08;
      else if(rate < 0.35)
         out_confidence = -0.05;
     }

   if(next_state == SW_SM_STATE_TRIGGERED)
      out_reason = "triggered_state";
   else if(next_state == SW_SM_STATE_READY)
      out_reason = "ready_state";
   else if(next_state == SW_SM_STATE_MONITOR)
      out_reason = "monitor_state";
   else if(next_state == SW_SM_STATE_REJECTED)
      out_reason = "rejected_state";
   else
      out_reason = "forming_state";

   if(next_state == SW_SM_STATE_READY)
      out_confidence += 0.10;
   else if(next_state == SW_SM_STATE_MONITOR)
      out_confidence += 0.04;
   else if(next_state == SW_SM_STATE_REJECTED)
      out_confidence -= 0.08;

   return next_state;
  }

void ApplyMemoryAndNeuralBias(const MarketObservation &obs,
                               const ScenarioState &scenario,
                               const PolicyDecision &base_policy,
                               const SwingExperienceMemory &memory,
                               SwingStateMachine &sm,
                               PolicyDecision &out_policy)
  {
   double bias = 0.0;

   if(memory.count > 0)
     {
      double rate = memory.GetSuccessRateForState(obs.regime_state, obs.structure_state, scenario.scenario_id, base_policy.action);
      if(rate > 0.65)
         bias += 0.06;
      else if(rate < 0.35)
         bias -= 0.04;
     }

   double neural_signal = 0.0;
   neural_signal += (obs.structure_confidence / 100.0) * 0.22;
   neural_signal += (obs.liquidity_confidence / 100.0) * 0.20;
   neural_signal += (obs.orderflow_confidence / 100.0) * 0.20;
   neural_signal += scenario.confidence * 0.24;
   neural_signal += base_policy.confidence * 0.14;

   if(neural_signal > 0.80)
      bias += 0.04;
   else if(neural_signal < 0.45)
      bias -= 0.03;

   out_policy = base_policy;
   out_policy.confidence = Clamp01(out_policy.confidence + bias);
   sm.experience_bonus = bias;
  }

void RecordSwingExperienceSnapshot(SwingExperienceMemory &memory,
                                   const MarketObservation &obs,
                                   const ScenarioState &scenario,
                                   const PolicyDecision &policy,
                                   const double entry_price,
                                   const double exit_price,
                                   const double pnl)
  {
   TradeExperience exp;
   ZeroMemory(exp);

   exp.regime_state = obs.regime_state;
   exp.structure_state = obs.structure_state;
   exp.phase_state = obs.phase_state;
   exp.liquidity_state = obs.liquidity_state;
   exp.orderflow_state = obs.orderflow_state;
   exp.valuation_state = obs.valuation_state;
   exp.scenario_id = scenario.scenario_id;
   exp.action = policy.action;
   exp.entry_price = entry_price;
   exp.exit_price = exit_price;
   exp.pnl = pnl;
   exp.risk_reward = policy.confidence;
   exp.outcome_tag = (policy.action == PA_WAIT ? "pending" : "state_policy");

   memory.AddRecord(exp);
  }

class CBaseStrategyEngine
  {
public:
                     CBaseStrategyEngine(void) {}
   virtual          ~CBaseStrategyEngine(void) {}
   virtual void      Evaluate(const FeaturesPayload &features,
                              StrategyDecision &out_decision) = 0;
  };

//+------------------------------------------------------------------+
//| AI-ready strategy engine                                         |
//+------------------------------------------------------------------+
class CAIReadyStrategy : public CBaseStrategyEngine
  {
public:
                     CAIReadyStrategy();
   virtual void      Evaluate(const FeaturesPayload &features,
                              StrategyDecision &out_decision) override;
   bool              RunProfessionalSwingICT(const FeaturesPayload &features,
                                             SwingICTAnalysis &out);

private:
   void              out_features_to_ai(const FeaturesPayload &f,
                                        StrategyDecision &d);
   bool              BuildSwingLanding(const FeaturesPayload &f,
                                       SwingLanding &landing);
   bool              RunSwingICTAnalysis(const SwingLanding &landing, SwingICTAnalysis &out);

   void              ProjectSwingToStrategyDecision(const SwingLanding &landing,
                                                    const SwingICTAnalysis &analysis,
                                                    StrategyDecision &d);
   void              FillSwingFallbackDecision(StrategyDecision &d);
   void              FillNotebookAndRegime(const FeaturesPayload &f,
                                             const SwingICTAnalysis &analysis,
                                             StrategyDecision &d);

   void              CalculateScalpScores(const FeaturesPayload &f,
                                          StrategyDecision &out_decision);
   double            ComputeDynamicScalpScore(const FeaturesPayload &f,
                                              bool is_buy,
                                              ENUM_MARKET_REGIME regime);
   void AnalyzeSICTScenarioHypothesis(
                              SwingICTAnalysis &out,
                              bool bullish_continuation,
                              bool bearish_continuation,
                              bool bullish_reversal_after_raid,
                              bool bearish_reversal_after_raid,
                              bool failed_bullish_continuation,
                              bool failed_bearish_continuation,
                              bool rotational_environment,
                              bool unclear_delivery_environment,
                              bool bullish_forming_bias,
                              bool bearish_forming_bias,
                              bool bullish_monitor_bias,
                              bool bearish_monitor_bias);
   
   
   
   void              UpdateScalpDebugLog(bool ai_debug_mode);
//--------------------------------------------------------------   هلپر چاپ دیباگ خروجی تحلیل
string SwingSetupStateToString(const int state);
   string SwingArchetypeToString(const int archetype);
   string SwingFailureModeToString(const int failure_mode);
   string DumpSwingICTAnalysis(const SwingICTAnalysis &a);
//---------------------------------------------------------------

private:
   FeaturesPayload   last_features;

   double            scalp_buy_score;
   double            scalp_sell_score;
   double            final_scalp_buy_score;
   double            final_scalp_sell_score;

   double            SCALP_TREND_THRESHOLD;
   double            SCALP_RANGE_THRESHOLD;
   double            SCALP_STOPHUNT_THRESHOLD;

   double            BIAS_TREND_MULTIPLIER;
   double            BIAS_RANGE_MULTIPLIER;
   double            BIAS_STOPHUNT_MULTIPLIER;

   const double      SCALP_ACTIVATION_THRESHOLD;
   const double      SCALP_MSB_THRESHOLD;
   const double      SCALP_DISP_THRESHOLD;
   const double      SCALP_SWEEP_THRESHOLD;
   const double      SCALP_FVG_GAP_MAX_SIZE;

   ENUM_MARKET_REGIME last_regime;
   static datetime   last_scalp_debug_time;

   bool              scalp_debug_print_allowed;
   const int         DEBUG_SCALP_PRINT_INTERVAL_SEC;
   
  };

//====================================================================
// Static init
//====================================================================
datetime CAIReadyStrategy::last_scalp_debug_time = 0;

//+------------------------------------------------------------------+
//| Constructor                                                      |
//+------------------------------------------------------------------+
CAIReadyStrategy::CAIReadyStrategy() :
   scalp_buy_score(0.0),
   scalp_sell_score(0.0),
   final_scalp_buy_score(0.0),
   final_scalp_sell_score(0.0),
//==============================================  
   SCALP_TREND_THRESHOLD(1.8),
   SCALP_RANGE_THRESHOLD(2.2),
   SCALP_STOPHUNT_THRESHOLD(1.8),
//===============================================  
   SCALP_MSB_THRESHOLD(0.35),
   SCALP_DISP_THRESHOLD(0.3),
   SCALP_SWEEP_THRESHOLD(0.3),
//===============================================  
   BIAS_TREND_MULTIPLIER(0.85),
   BIAS_RANGE_MULTIPLIER(0.95),
   BIAS_STOPHUNT_MULTIPLIER(1.0),
//===============================================  
   SCALP_FVG_GAP_MAX_SIZE(1.5),
   SCALP_ACTIVATION_THRESHOLD(0.0)
  {
  }

//+------------------------------------------------------------------+
//| Evaluate: main strategy entry                                    |
//+------------------------------------------------------------------+
void CAIReadyStrategy::Evaluate(const FeaturesPayload &features,
                                StrategyDecision &out_decision)
{
   ZeroMemory(out_decision);
   out_decision.symbol = features.symbol;

   bool used_new_unit3_path = false;

   if(GEN_Enable_Swing_Engine || GEN_Enable_Scalp_Engine)
   {
      CUnit3Coordinator coordinator;
      SwingDecision swing_decision;
      ScalpDecision scalp_decision;
      Unit3DecisionBundle bundle;

      bool swing_ok = false;
      bool scalp_ok = false;

      if(GEN_Enable_Swing_Engine)
         swing_ok = coordinator.RunSwingPath(features, swing_decision);

      if(GEN_Enable_Scalp_Engine)
         scalp_ok = coordinator.RunScalpPath(features, scalp_decision);

      if(swing_ok || scalp_ok)
      {
         used_new_unit3_path = true;

         if(swing_ok)
         {
            out_decision.swing_conviction = swing_decision.confidence * 100.0;
            out_decision.swing_entry_price = (swing_decision.entry_price > 0.0 ? swing_decision.entry_price : features.price_fvg_mid);
            out_decision.swing_sl_price = (swing_decision.sl > 0.0 ? swing_decision.sl : 0.0);
            out_decision.swing_tp1_price = (swing_decision.tp > 0.0 ? swing_decision.tp : out_decision.swing_entry_price + 10.0);
            out_decision.swing_tp2_price = out_decision.swing_tp1_price + (out_decision.swing_tp1_price - out_decision.swing_entry_price) * 0.5;
            out_decision.swing_tp3_price = out_decision.swing_tp2_price + (out_decision.swing_tp2_price - out_decision.swing_entry_price) * 0.5;
            out_decision.swing_rr_estimate = (swing_decision.rr > 0.0 ? swing_decision.rr : (out_decision.swing_tp1_price > 0.0 ? MathAbs(out_decision.swing_tp1_price - out_decision.swing_entry_price) / MathMax(0.000001, MathAbs(out_decision.swing_entry_price - out_decision.swing_sl_price)) : 0.0));
            out_decision.swing_direction = (swing_decision.action == PA_PREPARE_BUY || swing_decision.action == PA_ENTER_LONG ? 1 : (swing_decision.action == PA_PREPARE_SELL || swing_decision.action == PA_ENTER_SHORT ? -1 : 0));
            out_decision.swing_setup_state = swing_decision.setup_state;
            out_decision.swing_failure_mode = swing_decision.failure_mode;
            out_decision.swing_valid_setup = (swing_decision.action != PA_WAIT && swing_decision.setup_state >= SW_SETUP_STATE_FORMING);
         }

         if(scalp_ok)
         {
            out_decision.scalp_signal_active = (scalp_decision.action != PA_WAIT && scalp_decision.setup_state >= SW_SETUP_STATE_FORMING);
            out_decision.scalp_direction = (scalp_decision.action == PA_PREPARE_BUY || scalp_decision.action == PA_ENTER_LONG ? 1 : (scalp_decision.action == PA_PREPARE_SELL || scalp_decision.action == PA_ENTER_SHORT ? -1 : 0));
            out_decision.scalp_conviction = scalp_decision.confidence * 100.0;
            out_decision.scalp_buy_score = (scalp_decision.action == PA_PREPARE_BUY || scalp_decision.action == PA_ENTER_LONG ? scalp_decision.confidence * 100.0 : 0.0);
            out_decision.scalp_sell_score = (scalp_decision.action == PA_PREPARE_SELL || scalp_decision.action == PA_ENTER_SHORT ? scalp_decision.confidence * 100.0 : 0.0);
            out_decision.scalp_final_buy_score = out_decision.scalp_buy_score;
            out_decision.scalp_final_sell_score = out_decision.scalp_sell_score;
            out_decision.conviction_score = MathMax(out_decision.swing_conviction, out_decision.scalp_conviction);
         }

         if(swing_ok || scalp_ok)
         {
            coordinator.ComposeFinalDecision(swing_decision, scalp_decision, bundle);
            out_decision.state_regime = (swing_ok ? swing_decision.belief.regime_id : (scalp_ok ? scalp_decision.belief.micro_regime_id : 0));
            out_decision.state_structure = (swing_ok ? swing_decision.belief.structure_id : (scalp_ok ? scalp_decision.belief.structure_id : 0));
            out_decision.state_phase = (swing_ok ? swing_decision.belief.phase_id : 0);
            out_decision.state_liquidity = (swing_ok ? swing_decision.belief.liquidity_id : (scalp_ok ? scalp_decision.belief.liquidity_id : 0));
            out_decision.state_orderflow = (swing_ok ? swing_decision.belief.orderflow_id : (scalp_ok ? scalp_decision.belief.orderflow_id : 0));
            out_decision.state_valuation = (swing_ok ? swing_decision.belief.valuation_id : 0);
            out_decision.state_scenario_id = (swing_ok ? swing_decision.scenario.scenario_id : (scalp_ok ? scalp_decision.scenario.scenario_id : 0));
            out_decision.policy_action = bundle.final_action;
            out_decision.policy_confidence = bundle.final_confidence;
            out_decision.policy_reason = (bundle.final_action != PA_WAIT ? "unit3_state_machine" : "unit3_wait_state");
            out_decision.state_machine_state = (bundle.final_action != PA_WAIT ? (bundle.final_confidence >= 0.75 ? SW_SM_STATE_READY : SW_SM_STATE_MONITOR) : SW_SM_STATE_REJECTED);
            out_decision.state_machine_confidence = bundle.final_confidence;
            out_decision.state_machine_reason = (bundle.final_action != PA_WAIT ? "state_machine_ready" : "state_machine_rejected");

            if(LOG_Enable_Swing_Logs && LOG_Enable_Scalp_Logs && GEN_Enable_Logging)
            {
               static datetime last_bundle_log_time = 0;
               if(TimeCurrent() - last_bundle_log_time >= MathMax(1, LOG_Swing_Interval_Sec))
               {
                  last_bundle_log_time = TimeCurrent();
                  Print("🧠 [UNIT3-BUNDLE] symbol=", features.symbol,
                        " final_action=", IntegerToString(bundle.final_action),
                        " final_confidence=", DoubleToString(bundle.final_confidence, 2),
                        " swing_tradeable=", (bundle.swing_enabled ? "1" : "0"),
                        " scalp_tradeable=", (bundle.scalp_enabled ? "1" : "0"));
               }
            }

            if(bundle.final_action == PA_PREPARE_BUY || bundle.final_action == PA_ENTER_LONG)
               out_decision.decision = DECISION_PREPARE_BUY;
            else if(bundle.final_action == PA_PREPARE_SELL || bundle.final_action == PA_ENTER_SHORT)
               out_decision.decision = DECISION_PREPARE_SELL;
            else
               out_decision.decision = DECISION_HOLD;
         }
      }
   }

   if(!used_new_unit3_path)
   {
      // -----------------------------
      // 1) Swing Engine (legacy fallback, disabled by default)
      // -----------------------------
      if(GEN_Enable_Legacy_Fallback && GEN_Enable_Swing_Engine)
      {
         out_features_to_ai(features, out_decision);
      }
      else
      {
         out_decision.swing_entry_price = 0.0;
         out_decision.swing_conviction  = 0.0;
         out_decision.swing_valid_setup = false;
         out_decision.swing_setup_state = SW_SETUP_STATE_INVALID;
         out_decision.swing_direction   = 0;
         out_decision.decision          = DECISION_HOLD;
      }

      // -----------------------------
      // 2) Scalp Engine (legacy fallback, disabled by default)
      // -----------------------------
      if(GEN_Enable_Legacy_Fallback && GEN_Enable_Scalp_Engine)
      {
         CalculateScalpScores(features, out_decision);
      }
      else
      {
         out_decision.scalp_signal_active = false;
         out_decision.scalp_direction     = 0;
         out_decision.scalp_conviction    = 0.0;
         out_decision.scalp_buy_score     = 0.0;
         out_decision.scalp_sell_score    = 0.0;
         out_decision.scalp_final_buy_score  = 0.0;
         out_decision.scalp_final_sell_score = 0.0;
      }
   }
}

//+------------------------------------------------------------------+
//| Dynamic scalp score                                              |
//+------------------------------------------------------------------+
double CAIReadyStrategy::ComputeDynamicScalpScore(const FeaturesPayload &f,
                                                  bool is_buy,
                                                  ENUM_MARKET_REGIME regime)
  {
   double score = 0.0;

   bool msb_ok = (f.ict_micro_structure_break_strength > SCALP_MSB_THRESHOLD);

   bool disp_ok_buy  = (f.ict_displacement_strength > SCALP_DISP_THRESHOLD &&
                        f.lance_candle_progression > 0);
   bool disp_ok_sell = (f.ict_displacement_strength > SCALP_DISP_THRESHOLD &&
                        f.lance_candle_progression < 0);

   bool sweep_ok_buy  = (f.ict_liquidity_sweep_reclaim_score > SCALP_SWEEP_THRESHOLD &&
                         f.lance_candle_progression > 0);
   bool sweep_ok_sell = (f.ict_liquidity_sweep_reclaim_score > SCALP_SWEEP_THRESHOLD &&
                         f.lance_candle_progression < 0);

   bool disp_ok  = (is_buy ? disp_ok_buy  : disp_ok_sell);
   bool sweep_ok = (is_buy ? sweep_ok_buy : sweep_ok_sell);

   // int pass = 0;
   // if(msb_ok)  pass++;
   // if(disp_ok) pass++;    //  شرط قبلی
   // if(sweep_ok) pass++;
   //if(pass < 1)
     // return 0.0;

  if(!msb_ok && !disp_ok && !sweep_ok)
    return 0.0;

  
   if(regime == REGIME_TREND)
     {
      score += 15.0;
      score += f.scalp_imbalance_fill_speed      * 5.0;
      score += f.scalp_micro_trendline_liquidity * 3.0;
      score += f.scalp_volume_imbalance_ratio    * 4.0;
      score += f.lance_candle_progression        * 3.0;
     }
   else if(regime == REGIME_RANGE)
     {
      score += 12.0;
      score += f.scalp_micro_choch_score     * 4.0;
      score += f.scalp_micro_liquidity_void  * 3.0;
      score += f.lance_sr_test_count         * 1.0;
     }
   else if(regime == REGIME_STOP_HUNT)
     {
      score += 12.0;
      score += f.scalp_breaker_block_rejection * 5.5;
      score += f.scalp_orderflow_delta_spike   * 5.0;
      score += f.scalp_micro_ob_mitigation     * 5.0;
      score += f.lance_volume_climax_ratio     * 4.0;
     }

   score *= (f.scalp_killzone_factor * 1.3);           //<<<<<<------------------------killzone

   return score;
  }

//+------------------------------------------------------------------+
//| Scalp scores + decision                                          |
//+------------------------------------------------------------------+
void CAIReadyStrategy::CalculateScalpScores(const FeaturesPayload &f,
                                            StrategyDecision &out_decision)
  {
   if(!GEN_Enable_Legacy_Fallback)
      return;
   
   last_features = f;
   out_decision.symbol = f.symbol;
   
   RegimeDiagnostic diag;
ENUM_MARKET_REGIME regime = DetectMarketRegime(f, diag);
last_regime = regime;

// تعریف درست:
RegimeDiagnostic last_regime_diag;

// مقداردهی درست:
last_regime_diag = diag;



   scalp_buy_score  = ComputeDynamicScalpScore(f, true,  regime);
   scalp_sell_score = ComputeDynamicScalpScore(f, false, regime);

   double bias_mult = 1.0;
   if(regime == REGIME_TREND)
      bias_mult = BIAS_TREND_MULTIPLIER;
   else if(regime == REGIME_RANGE)
      bias_mult = BIAS_RANGE_MULTIPLIER;
   else if(regime == REGIME_STOP_HUNT)
      bias_mult = BIAS_STOPHUNT_MULTIPLIER;

   if(f.ict_daily_bias_dir > 0 && scalp_sell_score > 0.0)
      scalp_sell_score *= bias_mult;

   if(f.ict_daily_bias_dir < 0 && scalp_buy_score > 0.0)
      scalp_buy_score *= bias_mult;

   switch(regime)
     {
      case REGIME_TREND:
         if(f.regime_tci < 0.5 || f.regime_trf < 0.5)
           {
            scalp_buy_score  *= 0.5;
            scalp_sell_score *= 0.5;
           }
         break;

      case REGIME_RANGE:
         if(f.regime_rbp < 2.0 || f.regime_mrs < 0.5)
           {
            scalp_buy_score  *= 0.7;
            scalp_sell_score *= 0.7;
           }
         else
           {
            double boost = 1.0 + MathMin(f.regime_meh_mel * 0.1, 1.0);
            scalp_buy_score  *= boost;
            scalp_sell_score *= boost;
           }
         break;

      case REGIME_STOP_HUNT:
         if(f.regime_scai < 1.2 || f.regime_rav < 1.2)
           {
            scalp_buy_score  *= 0.8;
            scalp_sell_score *= 0.8;
           }
         else
           {
            double absorb_boost = MathMin(f.regime_rav, 2.0);
            scalp_buy_score  *= absorb_boost;
            scalp_sell_score *= absorb_boost;
           }
         break;
     }

   double regime_threshold = 0.0;
   if(regime == REGIME_TREND)
      regime_threshold = SCALP_TREND_THRESHOLD;
   else if(regime == REGIME_RANGE)
      regime_threshold = SCALP_RANGE_THRESHOLD;
   else if(regime == REGIME_STOP_HUNT)
      regime_threshold = SCALP_STOPHUNT_THRESHOLD;

   final_scalp_buy_score  = (scalp_buy_score  >= regime_threshold ? scalp_buy_score  : 0.0);
   final_scalp_sell_score = (scalp_sell_score >= regime_threshold ? scalp_sell_score : 0.0);

   out_decision.scalp_buy_score        = scalp_buy_score;
   out_decision.scalp_sell_score       = scalp_sell_score;
   out_decision.scalp_final_buy_score  = final_scalp_buy_score;
   out_decision.scalp_final_sell_score = final_scalp_sell_score;

   out_decision.scalp_signal_active = false;
   out_decision.scalp_direction     = 0;

   if(final_scalp_buy_score > 0.0 && final_scalp_buy_score >= final_scalp_sell_score)
     {
      out_decision.scalp_signal_active = true;
      out_decision.scalp_direction     = 1;
     }
   else if(final_scalp_sell_score > 0.0)
     {
      out_decision.scalp_signal_active = true;
      out_decision.scalp_direction     = -1;
     }

   out_decision.scalp_conviction =
      MathMax(final_scalp_buy_score, final_scalp_sell_score);

   UpdateScalpDebugLog(AI_DEBUG_MODE);
  }

//+------------------------------------------------------------------+
//| Scalp debug log                                                  |
//+------------------------------------------------------------------+
void CAIReadyStrategy::UpdateScalpDebugLog(bool ai_debug_mode)
{
   // --- شرط اصلی فعال بودن دیباگ ---
   if(!ai_debug_mode || !AI_DEBUG_MODE)
      return;

   // --- کنترل تایمر مرکزی ---
   datetime now = TimeCurrent();
   debug_print_allowed = false;

   if(last_debug_time == 0)
      last_debug_time = now;

   if(now - last_debug_time >= DEBUG_PRINT_INTERVAL_SEC)
   {
      debug_print_allowed = false;
      last_debug_time = now;
   }

   // --- اگر اجازه چاپ نداریم، خروج ---
   if(!debug_print_allowed)
      return;

   // --- چاپ لاگ استاندارد ---
   ENUM_MARKET_REGIME regime = last_regime;

   PrintFormat("--- SCALP DEBUG LOG [%s] ---", TimeToString(now));
   PrintFormat("  Raw Buy Score: %.4f | Raw Sell Score: %.4f",
               scalp_buy_score, scalp_sell_score);
   PrintFormat("  Final Buy Score: %.4f | Final Sell Score: %.4f",
               final_scalp_buy_score, final_scalp_sell_score);

   string regime_name =
      (regime == REGIME_RANGE     ? "RANGE" :
       regime == REGIME_TREND     ? "TREND" :
       regime == REGIME_STOP_HUNT ? "STOP HUNT" : "UNKNOWN");

   PrintFormat("  Market Regime: %s (%d)", regime_name, (int)regime);
   PrintFormat("  Activation Threshold: %.2f", SCALP_ACTIVATION_THRESHOLD);

   PrintFormat("  MSB: %.4f | DISP: %.4f | SWEEP: %.4f",
               last_features.ict_micro_structure_break_strength,
               last_features.ict_displacement_strength,
               last_features.ict_liquidity_sweep_reclaim_score);

   PrintFormat("  TCI: %.4f | TRF: %.4f | RBP: %.4f | SCAI: %.4f | RAV: %.4f",
               last_features.regime_tci,
               last_features.regime_trf,
               last_features.regime_rbp,
               last_features.regime_scai,
               last_features.regime_rav);

   PrintFormat("----------------------------");

      //last_scalp_debug_time = current_time;     
  }
//+------------------------------------------------------------------+
//| swing debug log                                                  |
//+------------------------------------------------------------------+
  

//+------------------------------------------------------------------+
//| Swing core + buckets                                             |
//+------------------------------------------------------------------+
bool CAIReadyStrategy::RunProfessionalSwingICT(const FeaturesPayload &features,
                                                SwingICTAnalysis &out)
{
   SwingLanding landing;
   if(!BuildSwingLanding(features, landing))
      return false;

   return RunSwingICTAnalysis(landing, out);
}

bool CAIReadyStrategy::BuildSwingLanding(const FeaturesPayload &f,
                                         SwingLanding &landing)
{
   ZeroMemory(landing);

   landing.ok_ctx        = RunBucket1_Context(f, landing.ctx);
 
   landing.ok_phase      = RunBucket2_Phase(f, landing.ctx, landing.phase);
 
   landing.ok_zone       = RunBucket3_Zones(f, landing.ctx, landing.phase, landing.zone);
  
   landing.ok_liquidity  = RunBucket4_Liquidity(f,
                                                landing.ctx,
                                                landing.phase,
                                                landing.zone,
                                                landing.liquidity);


 
   landing.ok_orderflow  = RunBucket5_Orderflow(f,
                                                landing.ctx,
                                                landing.phase,
                                                landing.zone,
                                                landing.liquidity,
                                                landing.orderflow);



 
   CandidateZone candidate_zone;
   ZeroMemory(candidate_zone);

   candidate_zone.valid     = landing.zone.selected_zone_available;
   candidate_zone.type      = (ENUM_ZONE_TYPE)landing.zone.selected_zone_type;
   candidate_zone.side      = (ENUM_SWING_SIDE)landing.zone.selected_zone_side;
   candidate_zone.quality   = landing.zone.selected_zone_quality_percent;
   candidate_zone.ref_price = landing.zone.selected_zone_ref_price;
   candidate_zone.ob_price   = landing.zone.selected_ob_price;
   candidate_zone.fvg_mid   = landing.zone.selected_fvg_mid;
   candidate_zone.liq_level = landing.zone.selected_liq_level;
      // compute HTF POI distance in pips if HTF POI price is available in features
      if(f.price_htf_poi > 0.0 && candidate_zone.ref_price > 0.0 && f.pip_size > 0.0)
         candidate_zone.distance = MathAbs(f.price_htf_poi - candidate_zone.ref_price) / f.pip_size;
      else
         candidate_zone.distance = 0.0;

   RunBucket6_Entry(f,
                    candidate_zone,
                    landing.ctx,
                    landing.phase,
                    landing.zone,
                    landing.liquidity,
                    landing.orderflow,
                    landing.entry);

   // Passive tap: record Bucket6 entry blueprint
   BRLM_TapUnit6(f.symbol, landing.entry);

  

  
   // ok_entry فقط نشان‌دهنده‌ی populated بودن خروجی Bucket6 است
   // نه quality gate و نه policy filter
   landing.ok_entry =
      (
         landing.entry.zone_side == SWING_SIDE_BUY ||
         landing.entry.zone_side == SWING_SIDE_SELL ||
         landing.entry.aggressive_entry_price > 0.0 ||
         landing.entry.balanced_entry_price > 0.0 ||
         landing.entry.conservative_entry_price > 0.0 ||
         landing.entry.invalidation_reference_price > 0.0 ||
         landing.entry.execution_readiness_percent > 0.0 ||
         landing.entry.entry_clarity_percent > 0.0 ||
         landing.entry.model_fit_percent > 0.0 ||
         landing.entry.trigger_integrity_percent > 0.0
      );

   // جایگزین مستقیم return نهایی:
const bool critical_buckets_ok = landing.ok_ctx && landing.ok_phase && landing.ok_zone;
return critical_buckets_ok && 
      (landing.ok_ctx || landing.ok_phase || landing.ok_zone || 
       landing.ok_liquidity || landing.ok_orderflow || landing.ok_entry);
}

//---------------------------------------------------------------------
double ICTA_Clamp01_100(const double v)
{
   if(v < 0.0)
      return 0.0;

   if(v > 100.0)
      return 100.0;

   return v;
}

void ResolveLayeredInvalidationPlan(const SwingLanding &landing,
                                    const int direction,
                                    const int setup_state,
                                    const double entry_price,
                                    const double invalidation_reference_price,
                                    double &structural_invalid,
                                    double &execution_invalid,
                                    double &timing_invalid,
                                    string &invalidation_note)
{
   structural_invalid = 0.0;
   execution_invalid  = 0.0;
   timing_invalid     = 0.0;
   invalidation_note  = "";

   if(entry_price <= 0.0 || invalidation_reference_price <= 0.0 || direction == 0)
   {
      invalidation_note = "invalidation_missing";
      return;
   }

   double raw_distance = MathAbs(entry_price - invalidation_reference_price);
   if(raw_distance <= 0.0)
   {
      invalidation_note = "invalidation_missing";
      return;
   }

   double readiness_pressure = (100.0 - landing.entry.execution_readiness_percent) * 0.0012;
   double clarity_pressure    = (100.0 - landing.entry.entry_clarity_percent) * 0.0010;
   double conflict_pressure   = landing.zone.zone_conflict_percent * 0.0010;
   double model_pressure      = 0.0;

   if(landing.phase.phase_clarity_percent < 55.0)
      model_pressure += 0.02;

   if(landing.liquidity.reclaim_confirmed_flag)
      model_pressure += 0.01;

   if(setup_state == SW_SETUP_STATE_MONITOR || setup_state == SW_SETUP_STATE_FORMING)
      model_pressure += 0.03;
   else if(setup_state == SW_SETUP_STATE_READY || setup_state == SW_SETUP_STATE_TRIGGERED)
      model_pressure -= 0.01;

   double structural_buffer = raw_distance * (0.10 + readiness_pressure + clarity_pressure + conflict_pressure + model_pressure);
   if(structural_buffer < raw_distance * 0.05)
      structural_buffer = raw_distance * 0.05;
   if(structural_buffer > raw_distance * 0.25)
      structural_buffer = raw_distance * 0.25;

   double execution_buffer = structural_buffer * 0.55;
   double timing_buffer     = raw_distance * (0.32 + (setup_state == SW_SETUP_STATE_MONITOR || setup_state == SW_SETUP_STATE_FORMING ? 0.08 : 0.0));
   if(timing_buffer < raw_distance * 0.22)
      timing_buffer = raw_distance * 0.22;
   if(timing_buffer > raw_distance * 0.45)
      timing_buffer = raw_distance * 0.45;

   if(direction > 0)
   {
      structural_invalid = invalidation_reference_price - structural_buffer;
      execution_invalid  = invalidation_reference_price - execution_buffer;
      timing_invalid     = entry_price - timing_buffer;
   }
   else if(direction < 0)
   {
      structural_invalid = invalidation_reference_price + structural_buffer;
      execution_invalid  = invalidation_reference_price + execution_buffer;
      timing_invalid     = entry_price + timing_buffer;
   }

   if(direction > 0)
   {
      if(setup_state == SW_SETUP_STATE_READY || setup_state == SW_SETUP_STATE_TRIGGERED)
         invalidation_note = "tight_long_invalidation";
      else if(setup_state == SW_SETUP_STATE_MONITOR || setup_state == SW_SETUP_STATE_FORMING)
         invalidation_note = "forming_long_invalidation";
      else
         invalidation_note = "generic_long_invalidation";
   }
   else
   {
      if(setup_state == SW_SETUP_STATE_READY || setup_state == SW_SETUP_STATE_TRIGGERED)
         invalidation_note = "tight_short_invalidation";
      else if(setup_state == SW_SETUP_STATE_MONITOR || setup_state == SW_SETUP_STATE_FORMING)
         invalidation_note = "forming_short_invalidation";
      else
         invalidation_note = "generic_short_invalidation";
   }
}

double ICTA_Clamp100(const double v)
{
   return ICTA_Clamp01_100(v);
}

double ICTA_Abs01_100(double v)
{
   if(v < 0.0)
      v = -v;

   if(v > 100.0)
      v = 100.0;

   return v;
}

void ResetSwingICTAnalysis(SwingICTAnalysis &out)
{
   ZeroMemory(out);

   out.direction         = 0;
   out.valid_setup       = false;
   out.execution_model   = SW_EXEC_MODEL_NONE;
   out.target_side       = SW_TARGET_SIDE_NONE;
   out.setup_state       = SW_SETUP_STATE_INVALID;

   out.setup_archetype   = SW_ARCHETYPE_NONE;
   out.failure_mode      = SW_FAILURE_NONE;
   out.no_trade_flags    = SW_REASON_NONE;

   out.scenario_label    = "";
   out.narrative_text    = "";
   out.execution_text    = "";
   out.no_trade_reason   = "";

   out.structure_narrative = "";
   out.liquidity_narrative = "";
   out.execution_narrative = "";
   out.target_narrative    = "";
   out.risk_narrative      = "";
   out.archetype_label     = "";
   out.failure_label       = "";

   out.structural_confidence = 0.0;
   out.liquidity_confidence  = 0.0;
   out.execution_confidence  = 0.0;
   out.timing_confidence     = 0.0;
   out.target_confidence     = 0.0;

   out.context_alignment_score   = 0.0;
   out.delivery_quality_score    = 0.0;
   out.timing_quality_score      = 0.0;
   out.target_quality_score      = 0.0;
   out.expected_path_cleanliness = 0.0;

   out.narrative_stability_score = 0.0;
   out.ambiguity_score           = 0.0;

   out.target_valid              = 0;
   out.invalidation_valid        = 0;

   out.entry_price                   = 0.0;
   out.aggressive_entry_price        = 0.0;
   out.balanced_entry_price          = 0.0;
   out.conservative_entry_price      = 0.0;
   out.invalidation_reference_price  = 0.0;

   out.sl_price                      = 0.0;
   out.tp1_price                     = 0.0;
   out.tp2_price                     = 0.0;
   out.tp3_price                     = 0.0;
   out.rr_estimate                   = 0.0;

   out.first_objective_price         = 0.0;
   out.main_objective_price          = 0.0;
   out.stretch_objective_price       = 0.0;

   out.structural_invalidation_price = 0.0;
   out.execution_invalidation_price  = 0.0;
   out.timing_invalidation_price     = 0.0;
}

void BuildInformationCompleteness(
   const SwingLanding &landing,
   SwingICTAnalysis &out,
   bool &has_ctx,
   bool &has_phase,
   bool &has_zone,
   bool &has_liq,
   bool &has_of,
   bool &has_entry,
   int &missing_count
)
{
   has_ctx   = landing.ok_ctx;
   has_phase = landing.ok_phase;
   has_zone  = landing.ok_zone;
   has_liq   = landing.ok_liquidity;
   has_of    = landing.ok_orderflow;
   has_entry = (landing.ok_entry && landing.entry.valid);

   missing_count = 0;

   if(!has_ctx)   { out.no_trade_flags |= SW_REASON_CTX_MISSING;       missing_count++; }
   if(!has_phase) { out.no_trade_flags |= SW_REASON_PHASE_MISSING;     missing_count++; }
   if(!has_zone)  { out.no_trade_flags |= SW_REASON_ZONE_MISSING;      missing_count++; }
   if(!has_liq)   { out.no_trade_flags |= SW_REASON_LIQUIDITY_MISSING; missing_count++; }
   if(!has_of)    { out.no_trade_flags |= SW_REASON_ORDERFLOW_MISSING; missing_count++; }
   if(!has_entry) { out.no_trade_flags |= SW_REASON_ENTRY_MISSING;     missing_count++; }
}

void ResolveStructuralThesis(
   const SwingLanding &landing,
   const bool has_ctx,
   SwingICTAnalysis &out,
   int &structural_dir,
   double &structural_conf,
   bool &structure_clear,
   bool &structure_fragile,
   bool &structure_bullish,
   bool &structure_bearish
)
{
   structural_dir    = 0;
   structural_conf   = 0.0;
   structure_clear   = false;
   structure_fragile = false;
   structure_bullish = false;
   structure_bearish = false;

   if(has_ctx)
   {
      structural_dir = landing.ctx.structure_bias_dir;

      structural_conf =
         landing.ctx.structure_bias_strength_percent * 0.28 +
         landing.ctx.htf_context_support_percent * 0.28 +
         landing.ctx.context_clarity_percent * 0.26 +
         landing.ctx.trend_dominance_percent * 0.10 +
         landing.ctx.structural_continuation_quality_percent * 0.08;

      structure_fragile =
         (landing.ctx.structural_transition_risk_percent >= 78.0);

      structure_clear =
         (structural_dir != 0 &&
          structural_conf >= 48.0 &&
          !structure_fragile);

      structure_bullish = (structural_dir > 0);
      structure_bearish = (structural_dir < 0);

      out.structural_confidence = structural_conf;

      out.context_alignment_score =
         landing.ctx.htf_context_support_percent * 0.42 +
         landing.ctx.context_clarity_percent * 0.38 +
         (100.0 - landing.ctx.structural_transition_risk_percent) * 0.20;

      if(structure_bullish)
         out.structure_narrative = "Bullish structural bias is present.";
      else if(structure_bearish)
         out.structure_narrative = "Bearish structural bias is present.";
      else
         out.structure_narrative = "Structural bias is unclear.";

      if(landing.ctx.mss_strength_percent >= 65.0)
         out.structure_narrative += " MSS is strong and structural follow-through is present.";
      if(landing.ctx.choch_strength_percent >= 65.0)
         out.structure_narrative += " CHOCH is present and transition risk is rising.";
      if(landing.ctx.equal_high_low_pressure_percent >= 60.0)
         out.structure_narrative += " Equal highs/lows are compressing the range.";
      if(landing.ctx.hh_lh_quality_percent >= 60.0)
         out.structure_narrative += " HH/LH structure is coherent.";

      if(structure_fragile)
         out.structure_narrative += " Structural transition risk is elevated.";
      else if(structure_clear)
         out.structure_narrative += " Structure is reasonably clear and supportive.";
   }
   else
   {
      out.structure_narrative = "Structural context is missing.";
   }
}

void InterpretPhaseState(
   const SwingLanding &landing,
   const bool has_phase,
   const int structural_dir,
   SwingICTAnalysis &out,
   int &phase_dir,
   bool &phase_supports_structure,
   bool &phase_warns_reversal,
   bool &phase_is_transitional,
   bool &phase_is_range,
   bool &phase_is_continuation,
   bool &phase_is_stop_hunt_shift
)
{
   phase_dir                = 0;
   phase_supports_structure = false;
   phase_warns_reversal     = false;
   phase_is_transitional    = false;
   phase_is_range           = false;
   phase_is_continuation    = false;
   phase_is_stop_hunt_shift = false;

   if(has_phase)
   {
      phase_dir = landing.phase.mss_direction;

      if(landing.phase.phase_state == SWING_PHASE_STATE_CONTINUATION)
      {
         phase_is_continuation = true;
         phase_supports_structure = true;
      }
      else if(landing.phase.phase_state == SWING_PHASE_STATE_TRANSITIONAL)
      {
         phase_is_transitional = true;
      }
      else if(landing.phase.phase_state == SWING_PHASE_STATE_STOP_HUNT_TRANSITION)
      {
         phase_is_transitional = true;
         phase_is_stop_hunt_shift = true;
      }
      else if(landing.phase.phase_state == SWING_PHASE_STATE_RANGE_ROTATION)
      {
         phase_is_range = true;
      }

      bool phase_has_inertia = (landing.phase.phase_inertia_percent >= 60.0);
      bool phase_has_transition_risk = (landing.phase.phase_transition_risk_percent >= 55.0);
      bool phase_has_conflict = (landing.phase.phase_conflict_percent >= 55.0);
      bool phase_has_continuation_bias = (landing.phase.continuation_probability_percent >= 60.0);

      if(landing.phase.reversal_pressure_percent >= 88.0)
         phase_warns_reversal = true;

      if(phase_has_transition_risk && !phase_is_continuation)
         phase_warns_reversal = true;
      if(phase_has_conflict && !phase_is_continuation)
         phase_warns_reversal = true;

      if(phase_has_continuation_bias && phase_dir != 0 && phase_dir == structural_dir)
         phase_supports_structure = true;

      out.timing_quality_score =
         (phase_is_continuation ?
            (42.0 + landing.phase.phase_inertia_percent * 0.30 + landing.phase.continuation_probability_percent * 0.18 - landing.phase.phase_conflict_percent * 0.12)
            : 0.0) +
         (phase_is_stop_hunt_shift ?
            (50.0 + landing.phase.phase_transition_risk_percent * 0.22 - landing.phase.phase_conflict_percent * 0.10)
            : 0.0) +
         (phase_is_range ?
            (24.0 + landing.phase.phase_conflict_percent * 0.18 - landing.phase.phase_inertia_percent * 0.08)
            : 0.0);

      if(out.timing_quality_score > 100.0)
         out.timing_quality_score = 100.0;
      if(out.timing_quality_score < 12.0)
         out.timing_quality_score = 12.0;

      if(phase_dir != 0 && structural_dir != 0 && phase_dir != structural_dir)
         out.ambiguity_score += 18.0;

      if(phase_warns_reversal)
         out.ambiguity_score += 16.0;
      if(phase_has_conflict)
         out.ambiguity_score += 14.0;
      if(phase_has_transition_risk)
         out.ambiguity_score += 12.0;
      if(phase_has_inertia && phase_is_continuation)
         out.ambiguity_score -= 8.0;

      if(phase_is_range)
         out.structure_narrative += " Phase behavior is rotational/ranging.";
      else if(phase_is_continuation)
         out.structure_narrative += " Phase supports directional continuation.";
      else if(phase_is_stop_hunt_shift)
         out.structure_narrative += " Phase suggests stop-hunt transition behavior.";
      else if(phase_is_transitional)
         out.structure_narrative += " Phase is transitional.";

      if(phase_has_inertia)
         out.structure_narrative += " High phase inertia supports persistence.";
      if(phase_has_transition_risk)
         out.structure_narrative += " Phase transition risk is elevated.";
      if(phase_has_conflict)
         out.structure_narrative += " Phase conflict is elevated.";
   }
   else
   {
      out.timing_quality_score = 12.0;
      out.structure_narrative += " Phase information is missing.";
   }
}

void ResolveLiquidityIntent(
   const SwingLanding &landing,
   const bool has_liq,
   const bool has_phase,
   const int phase_dir,
   SwingICTAnalysis &out,
   int &liquidity_dir,
   bool &liquidity_event_valid,
   bool &liquidity_is_raid,
   bool &liquidity_reclaim_confirmed,
   bool &liquidity_trap_risk_high,
   bool &liquidity_bullish,
   bool &liquidity_bearish,
   bool &delivery_bullish,
   bool &delivery_bearish,
   bool &delivery_unclear,
   bool &raid_without_delivery
)
{
   liquidity_dir               = 0;
   liquidity_event_valid       = false;
   liquidity_is_raid           = false;
   liquidity_reclaim_confirmed = false;
   liquidity_trap_risk_high    = false;
   liquidity_bullish           = false;
   liquidity_bearish           = false;
   delivery_bullish            = false;
   delivery_bearish            = false;
   delivery_unclear            = false;
   raid_without_delivery       = false;

   if(has_liq)
   {
      liquidity_reclaim_confirmed =
         landing.liquidity.reclaim_confirmed_flag;

      liquidity_trap_risk_high =
         (landing.liquidity.trap_deception_risk_percent >= 68.0 ||
          landing.liquidity.false_sweep_risk_percent >= 68.0 ||
          landing.liquidity.liquidity_rejection_percent >= 70.0);

      if(landing.liquidity.sweep_down)
      {
         liquidity_is_raid = true;

         if(liquidity_reclaim_confirmed &&
            landing.liquidity.displacement_strength_percent >= 62.0 &&
            landing.liquidity.liquidity_acceptance_percent >= 42.0 &&
            landing.liquidity.sweep_reclaim_coherence_percent >= 40.0)
         {
            liquidity_dir = 1;
            liquidity_event_valid = true;
            delivery_bullish = true;
         }
         else
         {
            raid_without_delivery = true;
         }
      }
      else if(landing.liquidity.sweep_up)
      {
         liquidity_is_raid = true;

         if(liquidity_reclaim_confirmed &&
            landing.liquidity.displacement_strength_percent >= 58.0 &&
            landing.liquidity.liquidity_acceptance_percent >= 42.0 &&
            landing.liquidity.sweep_reclaim_coherence_percent >= 40.0)
         {
            liquidity_dir = -1;
            liquidity_event_valid = true;
            delivery_bearish = true;
         }
         else
         {
            raid_without_delivery = true;
         }
      }
      else
      {
         delivery_unclear = true;
      }

      liquidity_bullish = (liquidity_dir > 0);
      liquidity_bearish = (liquidity_dir < 0);

      if(has_phase)
      {
         if(phase_dir > 0 && liquidity_bullish)
            delivery_bullish = true;

         if(phase_dir < 0 && liquidity_bearish)
            delivery_bearish = true;

         if((phase_dir > 0 && liquidity_bearish) ||
            (phase_dir < 0 && liquidity_bullish))
         {
            delivery_unclear = true;
         }
      }

      out.delivery_quality_score =
         landing.liquidity.liquidity_acceptance_percent * 0.34 +
         landing.liquidity.sweep_reclaim_coherence_percent * 0.24 +
         landing.liquidity.liquidity_event_persistence_percent * 0.20 +
         landing.liquidity.cross_signal_agreement_percent * 0.14 +
         landing.liquidity.liquidity_side_confirmation_percent * 0.08 -
         landing.liquidity.liquidity_rejection_percent * 0.12 -
         landing.liquidity.trap_deception_risk_percent * 0.08 -
         landing.liquidity.false_sweep_risk_percent * 0.08;

      if(out.delivery_quality_score < 0.0) out.delivery_quality_score = 0.0;
      if(out.delivery_quality_score > 100.0) out.delivery_quality_score = 100.0;

      out.liquidity_confidence = out.delivery_quality_score;

      if(delivery_bullish)
         out.liquidity_narrative = "Liquidity behavior supports bullish delivery.";
      else if(delivery_bearish)
         out.liquidity_narrative = "Liquidity behavior supports bearish delivery.";
      else if(raid_without_delivery)
         out.liquidity_narrative = "Liquidity raid occurred without reliable delivery confirmation.";
      else
         out.liquidity_narrative = "Liquidity behavior is unclear.";

      if(liquidity_trap_risk_high)
         out.liquidity_narrative += " Trap/false-sweep risk is elevated.";
   }
   else
   {
      delivery_unclear = true;
      out.liquidity_confidence = 12.0;
      out.liquidity_narrative = "Liquidity information is missing.";
   }
}

   void QualifyExecutionZone(
   const SwingLanding &landing,
   const bool has_zone,
   const int structural_dir,
   SwingICTAnalysis &out,
   bool &zone_supports_buy,
   bool &zone_supports_sell,
   bool &zone_is_actionable,
   bool &zone_is_midrange_or_weak,
   bool &zone_conflicts_with_bias,
   double &zone_quality,
   double &zone_reaction_prob,
   double &zone_confluence,
   double &zone_location_eff,
   double &zone_clarity,
   int &zone_side
)
{
   zone_supports_buy        = false;
   zone_supports_sell       = false;
   zone_is_actionable       = false;
   zone_is_midrange_or_weak = false;
   zone_conflicts_with_bias = false;
   zone_quality             = 0.0;
   zone_reaction_prob       = 0.0;
   zone_confluence          = 0.0;
   zone_location_eff        = 0.0;
   zone_clarity             = 0.0;
   zone_side                = 0;

   if(has_zone)
   {
      zone_quality       = landing.zone.selected_zone_quality_percent;
      zone_reaction_prob = landing.zone.reaction_probability_percent;
      zone_confluence    = landing.zone.pd_array_confluence_percent;
      zone_location_eff  = landing.zone.location_efficiency_percent;
      zone_clarity       = landing.zone.zone_clarity_percent;
      zone_side          = landing.zone.selected_zone_side;

      zone_supports_buy =
         (landing.zone.selected_zone_available &&
          zone_side > 0 &&
          zone_quality >= 42.0 &&
          zone_reaction_prob >= 40.0 &&
          zone_confluence >= 38.0);

      zone_supports_sell =
         (landing.zone.selected_zone_available &&
          zone_side < 0 &&
          zone_quality >= 42.0 &&
          zone_reaction_prob >= 40.0 &&
          zone_confluence >= 38.0);

      zone_is_actionable = (zone_supports_buy || zone_supports_sell);

      zone_is_midrange_or_weak =
         (!landing.zone.selected_zone_available ||
          zone_location_eff < 42.0 ||
          zone_clarity < 40.0 ||
          zone_confluence < 38.0);

      if(structural_dir > 0 && zone_supports_sell)
         zone_conflicts_with_bias = true;

      if(structural_dir < 0 && zone_supports_buy)
         zone_conflicts_with_bias = true;

      out.execution_confidence =
         zone_quality * 0.32 +
         zone_reaction_prob * 0.30 +
         zone_confluence * 0.22 +
         zone_clarity * 0.16;

      if(zone_conflicts_with_bias)
         out.execution_confidence -= 22.0;

      if(out.execution_confidence < 0.0) out.execution_confidence = 0.0;
      if(out.execution_confidence > 100.0) out.execution_confidence = 100.0;

      if(zone_supports_buy)
         out.execution_narrative = "PD array/zone supports buy-side execution.";
      else if(zone_supports_sell)
         out.execution_narrative = "PD array/zone supports sell-side execution.";
      else
         out.execution_narrative = "PD array/zone is weak or not actionable.";

      if(zone_is_midrange_or_weak)
         out.execution_narrative += " Zone quality/location appears weak or midrange.";
   }
   else
   {
      out.execution_confidence = 10.0;
      out.execution_narrative = "PD array/zone information is missing.";
   }
}

void ConfirmOrderflow(
   const SwingLanding &landing,
   const bool has_of,
   const int structural_dir,
   const bool delivery_bullish,
   const bool delivery_bearish,
   const bool liquidity_bullish,
   const bool liquidity_bearish,
   const bool phase_is_continuation,
   const bool phase_is_stop_hunt_shift,
   SwingICTAnalysis &out,
   bool &orderflow_confirms_buy,
   bool &orderflow_confirms_sell,
   bool &orderflow_is_weak,
   bool &orderflow_conflict
)
{
   orderflow_confirms_buy  = false;
   orderflow_confirms_sell = false;
   orderflow_is_weak       = false;
   orderflow_conflict      = false;

   if(has_of)
   {
      orderflow_is_weak =
         (landing.orderflow.orderflow_clarity_percent < 38.0 ||
          landing.orderflow.pressure_stability_percent < 38.0);

      orderflow_conflict =
         (landing.orderflow.orderflow_conflict_percent >= 82.0);

      if(!orderflow_is_weak && !orderflow_conflict)
      {
         if((structural_dir > 0) || delivery_bullish || liquidity_bullish)
            orderflow_confirms_buy = true;

         if((structural_dir < 0) || delivery_bearish || liquidity_bearish)
            orderflow_confirms_sell = true;
      }

      double of_component =
         landing.orderflow.orderflow_clarity_percent * 0.48 +
         landing.orderflow.pressure_stability_percent * 0.35 +
         (100.0 - landing.orderflow.orderflow_conflict_percent) * 0.17;

      out.execution_confidence =
         out.execution_confidence * 0.62 + of_component * 0.38;

      out.timing_confidence =
         landing.orderflow.orderflow_clarity_percent * 0.35 +
         landing.orderflow.pressure_stability_percent * 0.38 +
         (phase_is_continuation ? 22.0 : 0.0) +
         (phase_is_stop_hunt_shift ? 15.0 : 0.0);

      if(out.timing_confidence > 100.0)
         out.timing_confidence = 100.0;

      if(orderflow_conflict)
         out.execution_narrative += " Orderflow conflict is elevated.";
      else if(orderflow_is_weak)
         out.execution_narrative += " Orderflow confirmation is weak.";
      else
         out.execution_narrative += " Orderflow confirmation is supportive.";
   }
   else
   {
      out.timing_confidence = MathMax(out.timing_confidence, 12.0);
      out.execution_narrative += " Orderflow information is missing.";
   }
}

void ResolveEntryState(
   const SwingLanding &landing,
   const bool has_entry,
   SwingICTAnalysis &out,
   bool &entry_ready,
   bool &entry_early,
   bool &entry_late,
   bool &entry_invalid,
   bool &entry_quality_ok,
   bool &entry_triggered
)
{
   entry_ready      = false;
   entry_early      = false;
   entry_late       = false;
   entry_invalid    = false;
   entry_quality_ok = false;
   entry_triggered  = false;

   if(has_entry)
   {
      entry_quality_ok =
         (landing.entry.trigger_integrity_percent >= 38.0 &&
          landing.entry.execution_readiness_percent >= 42.0 &&
          landing.entry.entry_clarity_percent >= 40.0);

      if(landing.entry.entry_state == SW_ENTRY_STATE_READY ||
         landing.entry.entry_state == SW_ENTRY_STATE_MATURE)
      {
         entry_ready = true;
      }
      else if(landing.entry.entry_state == SW_ENTRY_STATE_BUILDING)
      {
         entry_early = true;
      }
      else if(landing.entry.entry_state == SW_ENTRY_STATE_LATE)
      {
         entry_late = true;
      }
      else if(landing.entry.entry_state == SW_ENTRY_STATE_INVALID)
      {
         entry_invalid = true;
      }
#ifdef SW_ENTRY_STATE_TRIGGERED
      else if(landing.entry.entry_state == SW_ENTRY_STATE_TRIGGERED)
      {
         entry_triggered = true;
      }
#endif

      double entry_component =
         landing.entry.trigger_integrity_percent * 0.44 +
         landing.entry.execution_readiness_percent * 0.34 +
         landing.entry.entry_clarity_percent * 0.22;

      out.execution_confidence =
         out.execution_confidence * 0.68 + entry_component * 0.32;

      if(out.execution_confidence > 100.0)
         out.execution_confidence = 100.0;
   }
}

void ResolveValuationBias(
   const bool has_zone,
   const bool zone_supports_buy,
   const bool zone_supports_sell,
   const double zone_location_eff,
   bool &in_discount,
   bool &in_premium,
   bool &valuation_supports_buy,
   bool &valuation_supports_sell,
   bool &valuation_neutral,
   bool &valuation_opposes_buy,
   bool &valuation_opposes_sell,
   bool &valuation_unclear
)
{
   in_discount              = false;
   in_premium               = false;
   valuation_supports_buy   = false;
   valuation_supports_sell  = false;
   valuation_neutral        = false;
   valuation_opposes_buy    = false;
   valuation_opposes_sell   = false;
   valuation_unclear        = false;

   if(has_zone)
   {
      if(zone_supports_buy)
      {
         if(zone_location_eff >= 50.0)
         {
            in_discount = true;
            valuation_supports_buy = true;
         }
         else if(zone_location_eff >= 42.0)
         {
            valuation_neutral = true;
         }
         else
         {
            valuation_opposes_buy = true;
         }
      }
      else if(zone_supports_sell)
      {
         if(zone_location_eff >= 50.0)
         {
            in_premium = true;
            valuation_supports_sell = true;
         }
         else if(zone_location_eff >= 42.0)
         {
            valuation_neutral = true;
         }
         else
         {
            valuation_opposes_sell = true;
         }
      }
      else
      {
         valuation_unclear = true;
      }
   }
   else
   {
      valuation_unclear = true;
   }
}

void ResolveTargetMapEvidence(
   const bool delivery_bullish,
   const bool delivery_bearish,
   const bool structure_bullish,
   const bool structure_bearish,
   const bool phase_supports_structure,
   const bool valuation_supports_buy,
   const bool valuation_supports_sell,
   SwingICTAnalysis &out,
   int &draw_on_liquidity_side,
   bool &target_map_clear,
   bool &target_side_aligned
)
{
   draw_on_liquidity_side = SW_TARGET_SIDE_NONE;
   target_map_clear       = false;
   target_side_aligned    = false;

   if(delivery_bullish)
   {
      draw_on_liquidity_side = SW_TARGET_SIDE_BUYSIDE;
      target_map_clear = true;
   }
   else if(delivery_bearish)
   {
      draw_on_liquidity_side = SW_TARGET_SIDE_SELLSIDE;
      target_map_clear = true;
   }
   else if(structure_bullish && phase_supports_structure)
   {
      draw_on_liquidity_side = SW_TARGET_SIDE_BUYSIDE;
      target_map_clear = true;
   }
   else if(structure_bearish && phase_supports_structure)
   {
      draw_on_liquidity_side = SW_TARGET_SIDE_SELLSIDE;
      target_map_clear = true;
   }

   if((draw_on_liquidity_side == SW_TARGET_SIDE_BUYSIDE && (structure_bullish || delivery_bullish)) ||
      (draw_on_liquidity_side == SW_TARGET_SIDE_SELLSIDE && (structure_bearish || delivery_bearish)))
   {
      target_side_aligned = true;
   }

   out.target_quality_score =
      (target_map_clear ? 55.0 : 20.0) +
      (target_side_aligned ? 25.0 : 0.0) +
      ((valuation_supports_buy || valuation_supports_sell) ? 10.0 : 0.0);

   if(out.target_quality_score > 100.0)
      out.target_quality_score = 100.0;

   if(target_map_clear)
      out.target_narrative = "Target-side draw on liquidity is identifiable.";
   else
      out.target_narrative = "Target-side draw on liquidity is unclear.";

   if(target_side_aligned)
      out.target_narrative += " Target side is aligned with directional thesis.";
   else
      out.target_narrative += " Target alignment is incomplete.";
}

void ResolveSessionDayState(
   const bool phase_is_range,
   const bool liquidity_event_valid,
   const bool phase_is_stop_hunt_shift,
   const bool phase_is_continuation,
   const bool structure_clear,
   const bool orderflow_conflict,
   const bool delivery_unclear,
   const bool orderflow_is_weak,
   bool &session_supportive,
   bool &session_neutral,
   bool &session_avoid,
   bool &expansion_day_behavior,
   bool &reversal_day_behavior,
   bool &range_day_behavior
)
{
   session_supportive     = false;
   session_neutral        = false;
   session_avoid          = false;
   expansion_day_behavior = false;
   reversal_day_behavior  = false;
   range_day_behavior     = false;

   if(phase_is_range)
   {
      range_day_behavior = true;
      session_avoid = true;
   }
   else if(liquidity_event_valid && phase_is_stop_hunt_shift)
   {
      reversal_day_behavior = true;
      session_supportive = true;
   }
   else if(phase_is_continuation && structure_clear && !orderflow_conflict)
   {
      expansion_day_behavior = true;
      session_supportive = true;
   }
   else if(delivery_unclear || orderflow_is_weak)
   {
      session_neutral = true;
   }
   else
   {
      session_neutral = true;
   }
}
//--------------------------------------------------------------
void ICTA_ResetScenario(SICTScenarioHypothesis &s)
{
   s.active = false;
   s.label = "";
   s.direction = 0;
   s.support_score = 0;
   s.contradiction_score = 0;
   s.fragility_score = 0;
   s.coherence_score = 0;
   s.confirmability_score = 0;
   s.execution_fit = 0;
   s.invalidation_cost = 0;
   s.dominance_score = 0;
   s.support_count = 0;
   s.conflict_count = 0;
   s.lifecycle = 0;
   s.scenario_valid = false;
   s.thesis = "";
   s.confirmation = "";
   s.invalidation = "";
   s.execution_plan = "";
}

void ICTA_AddSupport(SICTScenarioHypothesis &s,const int weight)
{
   s.support_score = (int)ICTA_Clamp01_100(s.support_score + weight);
   s.support_count++;
}

void ICTA_AddContradiction(SICTScenarioHypothesis &s,const int weight)
{
   s.contradiction_score = (int)ICTA_Clamp01_100(s.contradiction_score + weight);
   s.conflict_count++;
}

void ICTA_AddFragility(SICTScenarioHypothesis &s,const int weight)
{
   s.fragility_score = (int)ICTA_Clamp01_100(s.fragility_score + weight);
}

void ICTA_AddCoherence(SICTScenarioHypothesis &s,const int weight)
{
   s.coherence_score = (int)ICTA_Clamp01_100(s.coherence_score + weight);
}

void ICTA_AddConfirmability(SICTScenarioHypothesis &s,const int weight)
{
   s.confirmability_score = (int)ICTA_Clamp01_100(s.confirmability_score + weight);
}

void ICTA_AddExecutionFit(SICTScenarioHypothesis &s,const int weight)
{
   s.execution_fit = (int)ICTA_Clamp01_100(s.execution_fit + weight);
}

void ICTA_AddInvalidationCost(SICTScenarioHypothesis &s,const int weight)
{
   s.invalidation_cost = (int)ICTA_Clamp01_100(s.invalidation_cost + weight);
}

void ICTA_FinalizeScenario(SICTScenarioHypothesis &s)
{
   s.support_score        = (int)ICTA_Clamp01_100(s.support_score);
   s.contradiction_score  = (int)ICTA_Clamp01_100(s.contradiction_score);
   s.coherence_score      = (int)ICTA_Clamp01_100(s.coherence_score);
   s.confirmability_score = (int)ICTA_Clamp01_100(s.confirmability_score);
   s.fragility_score      = (int)ICTA_Clamp01_100(s.fragility_score);
   s.invalidation_cost    = (int)ICTA_Clamp01_100(s.invalidation_cost);
   s.execution_fit        = (int)ICTA_Clamp01_100(s.execution_fit);

   int base_score =
      (s.support_score * 30 +
       s.coherence_score * 20 +
       s.confirmability_score * 15 +
       s.execution_fit * 20) / 85;

   int penalty =
      (s.contradiction_score * 45 +
       s.fragility_score * 35 +
       s.invalidation_cost * 20) / 100;

   s.dominance_score = (int)ICTA_Clamp01_100(base_score - penalty + 50);

   if(s.dominance_score >= 70 && s.confirmability_score >= 55)
   {
      s.lifecycle      = 3;
      s.scenario_valid = true;
   }
   else if(s.dominance_score >= 58)
   {
      s.lifecycle      = 2;
      s.scenario_valid = true;
   }
   else if(s.dominance_score >= 45)
   {
      s.lifecycle      = 1;
      s.scenario_valid = true;
   }
   else
   {
      s.lifecycle      = 0;
      s.scenario_valid = false;
   }
}


void ICTA_BuildBullishContinuation(const SICTEvidenceBlock &e,SICTScenarioHypothesis &s)
{
   ICTA_ResetScenario(s);
   s.active    = true;
   s.label     = "bullish_continuation";
   s.direction = 1;

   if(e.strong_bull_structure)         { ICTA_AddSupport(s,24);      ICTA_AddCoherence(s,18); }
   if(e.phase_expansion)               { ICTA_AddSupport(s,16);      ICTA_AddCoherence(s,10); }
   if(e.phase_high_inertia)            { ICTA_AddSupport(s,12);      ICTA_AddConfirmability(s,10); }
   if(e.phase_high_continuation)       { ICTA_AddSupport(s,12);      ICTA_AddCoherence(s,8); }
   if(e.phase_high_conflict)           { ICTA_AddFragility(s,10); }
   if(e.phase_high_transition_risk)    { ICTA_AddFragility(s,12); }
   if(e.sellside_raid)                 { ICTA_AddSupport(s,14); }
   if(e.raid_with_delivery)            { ICTA_AddSupport(s,12);      ICTA_AddCoherence(s,10); }
   if(e.discount_zone && e.zone_is_actionable) { ICTA_AddSupport(s,18); ICTA_AddExecutionFit(s,18); }
   if(e.ob_zone && e.discount_zone)             { ICTA_AddSupport(s,10); }
   if(e.fvg_zone && e.discount_zone)            { ICTA_AddSupport(s, 8); }
   if(e.liq_zone && e.discount_zone)            { ICTA_AddSupport(s, 8); }
   if(e.orderflow_bullish)             { ICTA_AddSupport(s,16);      ICTA_AddConfirmability(s,18); }
   if(e.displacement_bullish)          { ICTA_AddSupport(s,10);      ICTA_AddConfirmability(s,12); }
   if(e.poi_persistent)                { ICTA_AddSupport(s,8); }
   if(e.target_map_clear && e.target_is_buyside) { ICTA_AddSupport(s,10); ICTA_AddCoherence(s,8); }

   if(e.entry_triggered)               ICTA_AddExecutionFit(s,26);
   else if(e.entry_ready)              ICTA_AddExecutionFit(s,20);
   else if(e.entry_monitor)            ICTA_AddExecutionFit(s,12);
   else if(e.entry_forming)            ICTA_AddExecutionFit(s,8);

   if(e.strong_bear_structure)         ICTA_AddContradiction(s,24);
   if(e.orderflow_bearish)             ICTA_AddContradiction(s,18);
   if(e.orderflow_conflict)            ICTA_AddContradiction(s,12);
   if(e.valuation_opposes_buy)         ICTA_AddContradiction(s,12);
   if(e.premium_zone)                  ICTA_AddContradiction(s,10);
   if(e.major_directional_conflict)    ICTA_AddContradiction(s,20);
   if(e.soft_directional_conflict)     ICTA_AddContradiction(s,10);

   if(e.raid_without_delivery)         ICTA_AddFragility(s,14);
   if(e.liquidity_trap_risk_high)      ICTA_AddFragility(s,16);
   if(e.entry_late)                    ICTA_AddFragility(s,14);
   if(e.entry_invalid)                 ICTA_AddFragility(s,20);
   if(!e.zone_is_actionable)           ICTA_AddFragility(s,18);
   if(e.no_trade_due_to_invalidation_wide) ICTA_AddInvalidationCost(s,18);
   if(e.no_trade_due_to_invalidation_side) ICTA_AddInvalidationCost(s,20);
   if(e.missing_count >= 4)            ICTA_AddFragility(s,12);

   s.thesis         = "Bullish continuation after downside liquidity interaction with supportive structure and delivery.";
   s.confirmation   = "Need sustained bullish orderflow, acceptance above reaction zone, and continuation toward buyside targets.";
   s.invalidation   = "Fails if bullish delivery disappears, reaction zone breaks, or bearish displacement reclaims control.";
   s.execution_plan = "Prefer execution on reclaim/hold or lower-timeframe confirmation inside discount/actionable zone.";

   ICTA_FinalizeScenario(s);
}

void ICTA_BuildBearishContinuation(const SICTEvidenceBlock &e,SICTScenarioHypothesis &s)
{
   ICTA_ResetScenario(s);
   s.active    = true;
   s.label     = "bearish_continuation";
   s.direction = -1;

   if(e.strong_bear_structure)         { ICTA_AddSupport(s,24);      ICTA_AddCoherence(s,18); }
   if(e.phase_expansion)               { ICTA_AddSupport(s,16);      ICTA_AddCoherence(s,10); }
   if(e.phase_high_inertia)            { ICTA_AddSupport(s,12);      ICTA_AddConfirmability(s,10); }
   if(e.phase_high_continuation)       { ICTA_AddSupport(s,12);      ICTA_AddCoherence(s,8); }
   if(e.phase_high_conflict)           { ICTA_AddFragility(s,10); }
   if(e.phase_high_transition_risk)    { ICTA_AddFragility(s,12); }
   if(e.buyside_raid)                  { ICTA_AddSupport(s,14); }
   if(e.raid_with_delivery)            { ICTA_AddSupport(s,12);      ICTA_AddCoherence(s,10); }
   if(e.premium_zone && e.zone_is_actionable) { ICTA_AddSupport(s,18); ICTA_AddExecutionFit(s,18); }
   if(e.ob_zone && e.premium_zone)             { ICTA_AddSupport(s,10); }
   if(e.fvg_zone && e.premium_zone)            { ICTA_AddSupport(s, 8); }
   if(e.liq_zone && e.premium_zone)            { ICTA_AddSupport(s, 8); }
   if(e.orderflow_bearish)             { ICTA_AddSupport(s,16);      ICTA_AddConfirmability(s,18); }
   if(e.displacement_bearish)          { ICTA_AddSupport(s,10);      ICTA_AddConfirmability(s,12); }
   if(e.poi_persistent)                { ICTA_AddSupport(s,8); }
   if(e.target_map_clear && e.target_is_sellside) { ICTA_AddSupport(s,10); ICTA_AddCoherence(s,8); }

   if(e.entry_triggered)               ICTA_AddExecutionFit(s,26);
   else if(e.entry_ready)              ICTA_AddExecutionFit(s,20);
   else if(e.entry_monitor)            ICTA_AddExecutionFit(s,12);
   else if(e.entry_forming)            ICTA_AddExecutionFit(s,8);

   if(e.strong_bull_structure)         ICTA_AddContradiction(s,24);
   if(e.orderflow_bullish)             ICTA_AddContradiction(s,18);
   if(e.orderflow_conflict)            ICTA_AddContradiction(s,12);
   if(e.valuation_opposes_sell)        ICTA_AddContradiction(s,12);
   if(e.discount_zone)                 ICTA_AddContradiction(s,10);
   if(e.major_directional_conflict)    ICTA_AddContradiction(s,20);
   if(e.soft_directional_conflict)     ICTA_AddContradiction(s,10);

   if(e.raid_without_delivery)         ICTA_AddFragility(s,14);
   if(e.liquidity_trap_risk_high)      ICTA_AddFragility(s,16);
   if(e.entry_late)                    ICTA_AddFragility(s,14);
   if(e.entry_invalid)                 ICTA_AddFragility(s,20);
   if(!e.zone_is_actionable)           ICTA_AddFragility(s,18);
   if(e.no_trade_due_to_invalidation_wide) ICTA_AddInvalidationCost(s,18);
   if(e.no_trade_due_to_invalidation_side) ICTA_AddInvalidationCost(s,20);
   if(e.missing_count >= 4)            ICTA_AddFragility(s,12);

   s.thesis         = "Bearish continuation after upside liquidity interaction with supportive structure and delivery.";
   s.confirmation   = "Need sustained bearish orderflow, acceptance below reaction zone, and continuation toward sellside targets.";
   s.invalidation   = "Fails if bearish delivery disappears, reaction zone is reclaimed, or bullish displacement takes control.";
   s.execution_plan = "Prefer execution on rejection/reclaim failure or lower-timeframe confirmation inside premium/actionable zone.";

   ICTA_FinalizeScenario(s);
  }

void ICTA_BuildBullishReversal(const SICTEvidenceBlock &e,SICTScenarioHypothesis &s)
{
   ICTA_ResetScenario(s);
   s.active    = true;
   s.label     = "bullish_reversal";
   s.direction = 1;

   if(e.sellside_raid)                 { ICTA_AddSupport(s,22); ICTA_AddCoherence(s,14); }
   if(e.raid_with_delivery)            { ICTA_AddSupport(s,16); ICTA_AddConfirmability(s,16); }
   if(e.phase_reversal_candidate)      { ICTA_AddSupport(s,18); ICTA_AddCoherence(s,16); }
   if(e.discount_zone)                 { ICTA_AddSupport(s,12); ICTA_AddExecutionFit(s,12); }
   if(e.ob_zone && e.discount_zone)     { ICTA_AddSupport(s, 8); }
   if(e.fvg_zone && e.discount_zone)    { ICTA_AddSupport(s, 6); }
   if(e.liq_zone && e.discount_zone)    { ICTA_AddSupport(s, 6); }
   if(e.htf_poi_close)                  { ICTA_AddSupport(s,10); }
   if(e.orderflow_bullish)             { ICTA_AddSupport(s,14); ICTA_AddConfirmability(s,18); }
   if(e.displacement_bullish)          { ICTA_AddSupport(s,14); ICTA_AddConfirmability(s,16); }
   if(e.entry_monitor || e.entry_ready || e.entry_triggered) ICTA_AddExecutionFit(s,16);

   if(e.strong_bear_structure)         ICTA_AddContradiction(s,16);
   if(e.poi_persistent)                { ICTA_AddSupport(s,8); }
   if(e.phase_distribution)            ICTA_AddContradiction(s,12);
   if(e.orderflow_bearish)             ICTA_AddContradiction(s,18);
   if(e.major_directional_conflict)    ICTA_AddContradiction(s,16);
   if(e.valuation_opposes_buy)         ICTA_AddContradiction(s,10);

   if(e.weak_structure)                ICTA_AddFragility(s,16);
   if(e.raid_without_delivery)         ICTA_AddFragility(s,18);
   if(e.unclear_delivery_environment)  ICTA_AddFragility(s,14);
   if(e.entry_late)                    ICTA_AddFragility(s,12);
   if(e.no_trade_due_to_invalidation_side) ICTA_AddInvalidationCost(s,20);
   if(e.missing_count >= 4)            ICTA_AddFragility(s,12);

   s.thesis         = "Bullish reversal scenario after sellside sweep if delivery shifts and acceptance builds.";
   s.confirmation   = "Need displacement up, orderflow shift, and failure to continue lower after the raid.";
   s.invalidation   = "Fails if post-raid price cannot hold, or bearish continuation resumes cleanly.";
   s.execution_plan = "Prefer monitor-to-ready transition after reclaim, displacement, or micro pullback confirmation.";

   ICTA_FinalizeScenario(s);
}

void ICTA_BuildBearishReversal(const SICTEvidenceBlock &e,SICTScenarioHypothesis &s)
{
   ICTA_ResetScenario(s);
   s.active    = true;
   s.label     = "bearish_reversal";
   s.direction = -1;

   if(e.buyside_raid)                  { ICTA_AddSupport(s,22); ICTA_AddCoherence(s,14); }
   if(e.raid_with_delivery)            { ICTA_AddSupport(s,16); ICTA_AddConfirmability(s,16); }
   if(e.phase_reversal_candidate)      { ICTA_AddSupport(s,18); ICTA_AddCoherence(s,16); }
   if(e.premium_zone)                  { ICTA_AddSupport(s,12); ICTA_AddExecutionFit(s,12); }
   if(e.ob_zone && e.premium_zone)     { ICTA_AddSupport(s, 8); }
   if(e.fvg_zone && e.premium_zone)    { ICTA_AddSupport(s, 6); }
   if(e.liq_zone && e.premium_zone)    { ICTA_AddSupport(s, 6); }
   if(e.htf_poi_close)                 { ICTA_AddSupport(s,10); }
   if(e.orderflow_bearish)             { ICTA_AddSupport(s,14); ICTA_AddConfirmability(s,18); }
   if(e.displacement_bearish)          { ICTA_AddSupport(s,14); ICTA_AddConfirmability(s,16); }
   if(e.entry_monitor || e.entry_ready || e.entry_triggered) ICTA_AddExecutionFit(s,16);

   if(e.strong_bull_structure)         ICTA_AddContradiction(s,16);
   if(e.poi_persistent)                { ICTA_AddSupport(s,8); }
   if(e.phase_accumulation)            ICTA_AddContradiction(s,12);
   if(e.orderflow_bullish)             ICTA_AddContradiction(s,18);
   if(e.major_directional_conflict)    ICTA_AddContradiction(s,16);
   if(e.valuation_opposes_sell)        ICTA_AddContradiction(s,10);

   if(e.weak_structure)                ICTA_AddFragility(s,16);
   if(e.raid_without_delivery)         ICTA_AddFragility(s,18);
   if(e.unclear_delivery_environment)  ICTA_AddFragility(s,14);
   if(e.entry_late)                    ICTA_AddFragility(s,12);
   if(e.no_trade_due_to_invalidation_side) ICTA_AddInvalidationCost(s,20);
   if(e.missing_count >= 4)            ICTA_AddFragility(s,12);

   s.thesis         = "Bearish reversal scenario after buyside sweep if delivery shifts and acceptance builds lower.";
   s.confirmation   = "Need displacement down, orderflow shift, and failure to continue higher after the raid.";
   s.invalidation   = "Fails if post-raid price cannot stay offered, or bullish continuation resumes cleanly.";
   s.execution_plan = "Prefer monitor-to-ready transition after rejection, displacement, or micro pullback confirmation.";

   ICTA_FinalizeScenario(s);
}

void ICTA_BuildRotationScenario(const SICTEvidenceBlock &e,SICTScenarioHypothesis &s)
{
   ICTA_ResetScenario(s);
   s.active    = true;
   s.label     = "rotation_unclear";
   s.direction = 0;

   if(e.rotational_environment)        { ICTA_AddSupport(s,24); ICTA_AddCoherence(s,20); }
   if(e.orderflow_conflict)            { ICTA_AddSupport(s,16); }
   if(e.valuation_unclear)             { ICTA_AddSupport(s,14); }
   if(!e.target_map_clear)             { ICTA_AddSupport(s,12); }
   if(e.unclear_delivery_environment)  { ICTA_AddSupport(s,16); }
   if(e.entry_forming || e.entry_potential) ICTA_AddExecutionFit(s,10);

   if(e.strong_bull_structure && e.orderflow_bullish && e.target_is_buyside) ICTA_AddContradiction(s,18);
   if(e.strong_bear_structure && e.orderflow_bearish && e.target_is_sellside) ICTA_AddContradiction(s,18);

   if(e.liquidity_trap_risk_high)      ICTA_AddFragility(s,10);
   if(e.missing_count >= 4)            ICTA_AddFragility(s,14);

   s.thesis         = "Market appears rotational or insufficiently committed; directional thesis is not yet dominant.";
   s.confirmation   = "Need clearer delivery, cleaner target map, and resolved orderflow alignment.";
   s.invalidation   = "Rotation thesis loses value once one directional narrative gains coherent delivery and acceptance.";
   s.execution_plan = "Prefer waiting, monitoring boundaries, and letting a directional scenario mature first.";

   ICTA_FinalizeScenario(s);
}

int ICTA_SelectBestScenario(SICTScenarioHypothesis &arr[],const int count)
{
   int best = -1;
   for(int i=0;i<count;i++)
   {
      if(!arr[i].active)
         continue;
      if(best < 0 || arr[i].dominance_score > arr[best].dominance_score)
         best = i;
   }
   return best;
}

int ICTA_SelectRunnerUpScenario(SICTScenarioHypothesis &arr[],const int count,const int best_index)
{
   int runner = -1;
   for(int i=0;i<count;i++)
   {
      if(i == best_index || !arr[i].active)
         continue;
      if(runner < 0 || arr[i].dominance_score > arr[runner].dominance_score)
         runner = i;
   }
   return runner;
}

//--------------------------------------------------------------
bool CAIReadyStrategy::RunSwingICTAnalysis(const SwingLanding &landing, SwingICTAnalysis &out)
{
   // ------------------------------------------------------------------
   // 0) Safe-ish explicit init for legacy + V4.2 fields
   // ------------------------------------------------------------------
   ResetSwingICTAnalysis(out);

   // ------------------------------------------------------------------
   // 1) Availability gates
   // ------------------------------------------------------------------
   bool has_ctx   = false;
   bool has_phase = false;
   bool has_zone  = false;
   bool has_liq   = false;
   bool has_of    = false;
   bool has_entry = false;
   int  missing_count = 0;

   BuildInformationCompleteness(
      landing,
      out,
      has_ctx,
      has_phase,
      has_zone,
      has_liq,
      has_of,
      has_entry,
      missing_count
   );

   // ------------------------------------------------------------------
   // 2) Structural bias resolution — CALIBRATED FOR HIGH PRECISION
   // ------------------------------------------------------------------
   int    structural_dir    = 0;
   double structural_conf   = 0.0;
   bool   structure_clear   = false;
   bool   structure_fragile = false;
   bool   structure_bullish = false;
   bool   structure_bearish = false;

   ResolveStructuralThesis(
      landing,
      has_ctx,
      out,
      structural_dir,
      structural_conf,
      structure_clear,
      structure_fragile,
      structure_bullish,
      structure_bearish
   );

   // ------------------------------------------------------------------
   // 3) Phase interpretation — CALIBRATED FOR HIGH PRECISION
   // ------------------------------------------------------------------
   int  phase_dir                = 0;
   bool phase_supports_structure = false;
   bool phase_warns_reversal     = false;
   bool phase_is_transitional    = false;
   bool phase_is_range           = false;
   bool phase_is_continuation    = false;
   bool phase_is_stop_hunt_shift = false;

   InterpretPhaseState(
      landing,
      has_phase,
      structural_dir,
      out,
      phase_dir,
      phase_supports_structure,
      phase_warns_reversal,
      phase_is_transitional,
      phase_is_range,
      phase_is_continuation,
      phase_is_stop_hunt_shift
   );

   // ------------------------------------------------------------------
   // 4) Liquidity intent / delivery resolution — CALIBRATED FOR HIGH PRECISION
   // ------------------------------------------------------------------
   int  liquidity_dir               = 0;
   bool liquidity_event_valid       = false;
   bool liquidity_is_raid           = false;
   bool liquidity_reclaim_confirmed = false;
   bool liquidity_trap_risk_high    = false;
   bool liquidity_bullish           = false;
   bool liquidity_bearish           = false;
   bool delivery_bullish            = false;
   bool delivery_bearish            = false;
   bool delivery_unclear            = false;
   bool raid_without_delivery       = false;

   ResolveLiquidityIntent(
      landing,
      has_liq,
      has_phase,
      phase_dir,
      out,
      liquidity_dir,
      liquidity_event_valid,
      liquidity_is_raid,
      liquidity_reclaim_confirmed,
      liquidity_trap_risk_high,
      liquidity_bullish,
      liquidity_bearish,
      delivery_bullish,
      delivery_bearish,
      delivery_unclear,
      raid_without_delivery
   );

   // ------------------------------------------------------------------
   // 5) PD array / zone qualification — CALIBRATED FOR HIGH PRECISION
   // ------------------------------------------------------------------
   bool   zone_supports_buy        = false;
   bool   zone_supports_sell       = false;
   bool   zone_is_actionable       = false;
   bool   zone_is_midrange_or_weak = false;
   bool   zone_conflicts_with_bias = false;
   double zone_quality             = 0.0;
   double zone_reaction_prob       = 0.0;
   double zone_confluence          = 0.0;
   double zone_location_eff        = 0.0;
   double zone_clarity             = 0.0;
   int    zone_side                = 0;

   QualifyExecutionZone(
      landing,
      has_zone,
      structural_dir,
      out,
      zone_supports_buy,
      zone_supports_sell,
      zone_is_actionable,
      zone_is_midrange_or_weak,
      zone_conflicts_with_bias,
      zone_quality,
      zone_reaction_prob,
      zone_confluence,
      zone_location_eff,
      zone_clarity,
      zone_side
   );

   // ------------------------------------------------------------------
   // 6) Orderflow confirmation — CALIBRATED FOR HIGH PRECISION
   // ------------------------------------------------------------------
   bool orderflow_confirms_buy  = false;
   bool orderflow_confirms_sell = false;
   bool orderflow_is_weak       = false;
   bool orderflow_conflict      = false;

   ConfirmOrderflow(
      landing,
      has_of,
      structural_dir,
      delivery_bullish,
      delivery_bearish,
      liquidity_bullish,
      liquidity_bearish,
      phase_is_continuation,
      phase_is_stop_hunt_shift,
      out,
      orderflow_confirms_buy,
      orderflow_confirms_sell,
      orderflow_is_weak,
      orderflow_conflict
   );

   // ------------------------------------------------------------------
   // 7) Entry execution state — CALIBRATED FOR HIGH PRECISION
   // ------------------------------------------------------------------
   bool entry_ready      = false;
   bool entry_early      = false;
   bool entry_late       = false;
   bool entry_invalid    = false;
   bool entry_quality_ok = false;
   bool entry_triggered  = false;

   ResolveEntryState(
      landing,
      has_entry,
      out,
      entry_ready,
      entry_early,
      entry_late,
      entry_invalid,
      entry_quality_ok,
      entry_triggered
   );

   // ------------------------------------------------------------------
   // 8) Valuation proxy: premium / discount — CALIBRATED FOR HIGH PRECISION
   // ------------------------------------------------------------------
   bool in_discount             = false;
   bool in_premium              = false;
   bool valuation_supports_buy  = false;
   bool valuation_supports_sell = false;
   bool valuation_neutral       = false;
   bool valuation_opposes_buy   = false;
   bool valuation_opposes_sell  = false;
   bool valuation_unclear       = false;

   ResolveValuationBias(
      has_zone,
      zone_supports_buy,
      zone_supports_sell,
      zone_location_eff,
      in_discount,
      in_premium,
      valuation_supports_buy,
      valuation_supports_sell,
      valuation_neutral,
      valuation_opposes_buy,
      valuation_opposes_sell,
      valuation_unclear
   );

   // ------------------------------------------------------------------
   // 9) Draw on liquidity / target-side
   // ------------------------------------------------------------------
   int  draw_on_liquidity_side = SW_TARGET_SIDE_NONE;
   bool target_map_clear       = false;
   bool target_side_aligned    = false;

   ResolveTargetMapEvidence(
      delivery_bullish,
      delivery_bearish,
      structure_bullish,
      structure_bearish,
      phase_supports_structure,
      valuation_supports_buy,
      valuation_supports_sell,
      out,
      draw_on_liquidity_side,
      target_map_clear,
      target_side_aligned
   );

   // ------------------------------------------------------------------
   // 10) Session / day-state proxy
   // ------------------------------------------------------------------
   bool session_supportive     = false;
   bool session_neutral        = false;
   bool session_avoid          = false;
   bool expansion_day_behavior = false;
   bool reversal_day_behavior  = false;
   bool range_day_behavior     = false;

   ResolveSessionDayState(
      phase_is_range,
      liquidity_event_valid,
      phase_is_stop_hunt_shift,
      phase_is_continuation,
      structure_clear,
      orderflow_conflict,
      delivery_unclear,
      orderflow_is_weak,
      session_supportive,
      session_neutral,
      session_avoid,
      expansion_day_behavior,
      reversal_day_behavior,
      range_day_behavior
   );

   // ------------------------------------------------------------------
   // 11) PD-array execution model
   // ------------------------------------------------------------------
   bool continuation_pd_model = false;
   bool reversal_pd_model     = false;
   bool pd_model_clear        = false;

   if(zone_is_actionable)
   {
      if(phase_supports_structure && !liquidity_is_raid)
      {
         continuation_pd_model = true;
         pd_model_clear = true;
      }
      else if(liquidity_event_valid && liquidity_is_raid)
      {
         reversal_pd_model = true;
         pd_model_clear = true;
      }
   }

   // ------------------------------------------------------------------
   // 12) Scenario flags
   // ------------------------------------------------------------------
   bool directional_conflict         = false;
   bool major_directional_conflict   = false;
   bool soft_directional_conflict    = false;

   bool bullish_continuation         = false;
   bool bearish_continuation         = false;
   bool bullish_reversal_after_raid  = false;
   bool bearish_reversal_after_raid  = false;
   bool failed_bullish_continuation  = false;
   bool failed_bearish_continuation  = false;
   bool rotational_environment       = false;
   bool unclear_delivery_environment = false;

   bool bullish_forming_bias         = false;
   bool bearish_forming_bias         = false;
   bool bullish_monitor_bias         = false;
   bool bearish_monitor_bias         = false;

   if(structural_dir != 0 &&
      liquidity_dir != 0 &&
      structural_dir != liquidity_dir)
   {
      directional_conflict = true;
      major_directional_conflict = true;
   }

   if(!major_directional_conflict)
   {
      if(structural_dir != 0 &&
         phase_dir != 0 &&
         structural_dir != phase_dir)
      {
         directional_conflict = true;
         soft_directional_conflict = true;
      }

      if((structure_bullish && delivery_bearish) ||
         (structure_bearish && delivery_bullish))
      {
         directional_conflict = true;
         soft_directional_conflict = true;
      }
   }

   if(phase_is_range)
      rotational_environment = true;

   if(delivery_unclear || (raid_without_delivery && !liquidity_event_valid))
      unclear_delivery_environment = true;

   bool bull_cont_structure_ok   = structure_bullish;
   bool bull_cont_phase_ok       = (phase_dir > 0 && phase_supports_structure);
   bool bull_cont_zone_ok        = zone_supports_buy && !zone_conflicts_with_bias;
   bool bull_cont_value_ok       = !valuation_opposes_buy;
   bool bull_cont_target_ok      = target_side_aligned;
   bool bull_cont_model_ok       = continuation_pd_model;
   bool bull_cont_delivery_ok    = !liquidity_trap_risk_high;
   bool bull_cont_timing_ok      = !phase_warns_reversal;
   bool bull_cont_conflict_ok    = !major_directional_conflict && !(soft_directional_conflict && phase_warns_reversal);

   bool bear_cont_structure_ok   = structure_bearish;
   bool bear_cont_phase_ok       = (phase_dir < 0 && phase_supports_structure);
   bool bear_cont_zone_ok        = zone_supports_sell && !zone_conflicts_with_bias;
   bool bear_cont_value_ok       = !valuation_opposes_sell;
   bool bear_cont_target_ok      = target_side_aligned;
   bool bear_cont_model_ok       = continuation_pd_model;
   bool bear_cont_delivery_ok    = !liquidity_trap_risk_high;
   bool bear_cont_timing_ok      = !phase_warns_reversal;
   bool bear_cont_conflict_ok    = !major_directional_conflict && !(soft_directional_conflict && phase_warns_reversal);

   if(bull_cont_structure_ok &&
      bull_cont_phase_ok &&
      bull_cont_zone_ok &&
      bull_cont_value_ok &&
      bull_cont_target_ok &&
      bull_cont_model_ok &&
      bull_cont_delivery_ok &&
      bull_cont_timing_ok &&
      bull_cont_conflict_ok)
   {
      bullish_continuation = true;
   }

   if(bear_cont_structure_ok &&
      bear_cont_phase_ok &&
      bear_cont_zone_ok &&
      bear_cont_value_ok &&
      bear_cont_target_ok &&
      bear_cont_model_ok &&
      bear_cont_delivery_ok &&
      bear_cont_timing_ok &&
      bear_cont_conflict_ok)
   {
      bearish_continuation = true;
   }

   bool bull_rev_event_ok        = liquidity_event_valid && liquidity_is_raid;
   bool bull_rev_delivery_ok     = delivery_bullish && !liquidity_trap_risk_high;
   bool bull_rev_zone_ok         = zone_supports_buy && !zone_is_midrange_or_weak;
   bool bull_rev_value_ok        = !valuation_opposes_buy;
   bool bull_rev_model_ok        = reversal_pd_model;
   bool bull_rev_conflict_ok     = !major_directional_conflict;

   bool bear_rev_event_ok        = liquidity_event_valid && liquidity_is_raid;
   bool bear_rev_delivery_ok     = delivery_bearish && !liquidity_trap_risk_high;
   bool bear_rev_zone_ok         = zone_supports_sell && !zone_is_midrange_or_weak;
   bool bear_rev_value_ok        = !valuation_opposes_sell;
   bool bear_rev_model_ok        = reversal_pd_model;
   bool bear_rev_conflict_ok     = !major_directional_conflict;

   if(bull_rev_event_ok &&
      bull_rev_delivery_ok &&
      bull_rev_zone_ok &&
      bull_rev_value_ok &&
      bull_rev_model_ok &&
      bull_rev_conflict_ok)
   {
      bullish_reversal_after_raid = true;
   }

   if(bear_rev_event_ok &&
      bear_rev_delivery_ok &&
      bear_rev_zone_ok &&
      bear_rev_value_ok &&
      bear_rev_model_ok &&
      bear_rev_conflict_ok)
   {
      bearish_reversal_after_raid = true;
   }

   bool bullish_context_ok =
      structure_bullish &&
      !major_directional_conflict &&
      !valuation_opposes_buy &&
      !zone_conflicts_with_bias;

   bool bearish_context_ok =
      structure_bearish &&
      !major_directional_conflict &&
      !valuation_opposes_sell &&
      !zone_conflicts_with_bias;

   bool bull_support_phase_dir   = (phase_dir > 0);
   bool bull_support_phase_align = phase_supports_structure;
   bool bull_support_delivery    = delivery_bullish;
   bool bull_support_orderflow   = orderflow_confirms_buy;

   bool bear_support_phase_dir   = (phase_dir < 0);
   bool bear_support_phase_align = phase_supports_structure;
   bool bear_support_delivery    = delivery_bearish;
   bool bear_support_orderflow   = orderflow_confirms_sell;

   int bull_weak_support_count =
      (int)bull_support_phase_dir +
      (int)bull_support_phase_align;

   int bull_strong_support_count =
      (int)bull_support_delivery +
      (int)bull_support_orderflow;

   int bear_weak_support_count =
      (int)bear_support_phase_dir +
      (int)bear_support_phase_align;

   int bear_strong_support_count =
      (int)bear_support_delivery +
      (int)bear_support_orderflow;

   bool bull_phase_conflicts_with_structure =
      structure_bullish &&
      (phase_dir < 0);

   bool bear_phase_conflicts_with_structure =
      structure_bearish &&
      (phase_dir > 0);

   bool bull_needs_stronger_support =
      rotational_environment ||
      unclear_delivery_environment ||
      soft_directional_conflict ||
      bull_phase_conflicts_with_structure;

   bool bear_needs_stronger_support =
      rotational_environment ||
      unclear_delivery_environment ||
      soft_directional_conflict ||
      bear_phase_conflicts_with_structure;

   bool bullish_min_support =
      bull_needs_stronger_support
      ? (bull_strong_support_count >= 1 || bull_weak_support_count >= 2)
      : (bull_strong_support_count >= 1 || bull_weak_support_count >= 1);

   bool bearish_min_support =
      bear_needs_stronger_support
      ? (bear_strong_support_count >= 1 || bear_weak_support_count >= 2)
      : (bear_strong_support_count >= 1 || bear_weak_support_count >= 1);

   bool bullish_monitor_ready =
      bullish_context_ok &&
      bullish_min_support &&
      zone_supports_buy &&
      target_side_aligned &&
      !entry_invalid;

   bool bearish_monitor_ready =
      bearish_context_ok &&
      bearish_min_support &&
      zone_supports_sell &&
      target_side_aligned &&
      !entry_invalid;

   bool bullish_forming_ready =
      bullish_context_ok &&
      bullish_min_support;

   bool bearish_forming_ready =
      bearish_context_ok &&
      bearish_min_support;

   if(!bullish_continuation && !bullish_reversal_after_raid)
   {
      if(bullish_monitor_ready &&
         (!entry_ready || !entry_quality_ok || valuation_unclear || unclear_delivery_environment || zone_is_midrange_or_weak))
      {
         bullish_monitor_bias = true;
      }
      else if(bullish_forming_ready)
      {
         bullish_forming_bias = true;
      }
   }

   if(!bearish_continuation && !bearish_reversal_after_raid)
   {
      if(bearish_monitor_ready &&
         (!entry_ready || !entry_quality_ok || valuation_unclear || unclear_delivery_environment || zone_is_midrange_or_weak))
      {
         bearish_monitor_bias = true;
      }
      else if(bearish_forming_ready)
      {
         bearish_forming_bias = true;
      }
   }

   if((bullish_monitor_bias || bullish_forming_bias) &&
      (bearish_monitor_bias || bearish_forming_bias))
   {
      bullish_monitor_bias = false;
      bearish_monitor_bias = false;
      bullish_forming_bias = false;
      bearish_forming_bias = false;
      directional_conflict = true;
      soft_directional_conflict = true;
   }

   if(structure_bullish &&
      (phase_warns_reversal ||
       zone_conflicts_with_bias ||
       delivery_bearish ||
       valuation_opposes_buy))
   {
      failed_bullish_continuation = true;
   }

   if(structure_bearish &&
      (phase_warns_reversal ||
       zone_conflicts_with_bias ||
       delivery_bullish ||
       valuation_opposes_sell))
   {
      failed_bearish_continuation = true;
   }
SICTEvidenceBlock ev;
SICTScenarioHypothesis scenarios[10];
SICTScenarioHypothesis best_scenario;

ZeroMemory(ev);
ICTA_ResetScenario(best_scenario);

// Map Bucket outputs to the SICT evidence block using available fields
ev.structural_bias = landing.ctx.structure_bias_dir;
// strong structure: bias exists and strength is reasonably high
ev.strong_bull_structure = (landing.ctx.structure_bias_dir == 1 && landing.ctx.structure_bias_strength_percent >= 60.0);
ev.strong_bear_structure = (landing.ctx.structure_bias_dir == -1 && landing.ctx.structure_bias_strength_percent >= 60.0);
// weak structure: low strength or high transition risk
ev.weak_structure = (landing.ctx.structure_bias_strength_percent < 30.0 || landing.ctx.structural_transition_risk_percent >= 60.0);

// Phase mappings
ev.phase_state = landing.phase.phase_state;
ev.phase_accumulation = landing.phase.continuation_condition;
ev.phase_distribution = landing.phase.range_condition;
ev.phase_expansion = landing.phase.stop_hunt_condition;
ev.phase_reversal_candidate = (landing.phase.reversal_absorption_percent >= 40.0);

// Liquidity/raid mappings
ev.buyside_raid = (landing.liquidity.sweep_detected_flag && landing.liquidity.sweep_up);
ev.sellside_raid = (landing.liquidity.sweep_detected_flag && landing.liquidity.sweep_down);
ev.raid_with_delivery = landing.liquidity.reclaim_confirmed_flag;
ev.displacement_bullish = (landing.liquidity.displacement_strength_percent > 0.0 && landing.liquidity.displacement_bias_percent >= 55.0);
ev.displacement_bearish = (landing.liquidity.displacement_strength_percent > 0.0 && landing.liquidity.displacement_bias_percent <= 45.0);

// Mirror liquidation flags
ev.buyside_liquidation = ev.buyside_raid;
ev.sellside_liquidation = ev.sellside_raid;
ev.liquidation_with_delivery = ev.raid_with_delivery;

// Zone valuation mapping
ev.zone_valuation = landing.zone.zone_state;
ev.discount_zone = (landing.zone.selected_zone_available && landing.zone.selected_zone_side == SWING_SIDE_BUY);
ev.premium_zone  = (landing.zone.selected_zone_available && landing.zone.selected_zone_side == SWING_SIDE_SELL);
ev.zone_is_actionable = (landing.zone.selected_zone_available && landing.zone.selected_zone_quality_percent >= SW_B3_Min_Zone_Quality);
ev.valuation_unclear = (landing.zone.zone_conflict_percent >= 65.0);
ev.valuation_opposes_buy = ev.premium_zone;
ev.valuation_opposes_sell = ev.discount_zone;

// Orderflow mappings
ev.orderflow_bullish = (landing.orderflow.orderflow_state == SWING_ORDERFLOW_STATE_BUY_PRESSURE || landing.orderflow.directional_orderflow_alignment_percent > 55.0);
ev.orderflow_bearish = (landing.orderflow.orderflow_state == SWING_ORDERFLOW_STATE_SELL_PRESSURE || landing.orderflow.directional_orderflow_alignment_percent < 45.0);
ev.orderflow_conflict = (landing.orderflow.orderflow_state == SWING_ORDERFLOW_STATE_MIXED || landing.orderflow.orderflow_state == SWING_ORDERFLOW_STATE_WEAK);

ev.target_is_buyside           = (draw_on_liquidity_side == SW_TARGET_SIDE_BUYSIDE);
ev.target_is_sellside          = (draw_on_liquidity_side == SW_TARGET_SIDE_SELLSIDE);
ev.target_buyside              = ev.target_is_buyside;
ev.target_sellside             = ev.target_is_sellside;
ev.target_map_clear            = target_map_clear;

   ev.ob_zone                    = (landing.zone.selected_zone_type == ZONE_OB);
   ev.fvg_zone                   = (landing.zone.selected_zone_type == ZONE_FVG);
   ev.liq_zone                   = (landing.zone.selected_zone_type == ZONE_LIQ_CLUSTER);
   ev.htf_poi_close              = (landing.ctx.htf_poi_proximity_percent >= 60.0);
   ev.selected_zone_price        = landing.entry.zone_ref_price;
   ev.selected_zone_ref_price    = landing.entry.zone_ref_price;
   ev.selected_ob_price          = landing.zone.selected_ob_price;
   ev.selected_fvg_mid           = landing.zone.selected_fvg_mid;
   ev.selected_liq_level         = landing.zone.selected_liq_level;
   ev.htf_poi_price              = landing.entry.htf_poi_price;
   ev.htf_poi_distance_pips      = landing.entry.htf_poi_distance_pips;

   // POI persistence: blend HTF POI proximity with selected zone quality
   ev.htf_poi_persistence_percent = ClampPercent(landing.ctx.htf_poi_proximity_percent * 0.65 + landing.zone.selected_zone_quality_percent * 0.35);
   ev.poi_persistent = (ev.htf_poi_persistence_percent >= 55.0);

   ev.entry_ready                = entry_ready;
   ev.entry_triggered            = entry_triggered;
   ev.entry_monitor              = (!entry_ready && !entry_triggered && !entry_late && !entry_invalid && has_entry);
   ev.entry_forming              = (landing.entry.entry_state == SW_ENTRY_STATE_BUILDING);
   ev.entry_potential            = (landing.entry.entry_state == SW_ENTRY_STATE_NOT_READY);
   ev.entry_late                 = entry_late;
   ev.entry_invalid              = entry_invalid;

   ev.raid_without_delivery      = raid_without_delivery;
   ev.liquidity_trap_risk_high   = liquidity_trap_risk_high;
   ev.unclear_delivery_environment = unclear_delivery_environment;
   ev.major_directional_conflict = major_directional_conflict;
   ev.soft_directional_conflict  = soft_directional_conflict;

for(int i=0; i<ArraySize(scenarios); i++)
   ICTA_ResetScenario(scenarios[i]);

ICTA_BuildBullishContinuation(ev,scenarios[0]);
ICTA_BuildBearishContinuation(ev,scenarios[1]);

AnalyzeSICTScenarioHypothesis(out,
    bullish_continuation,
    bearish_continuation,
    bullish_reversal_after_raid,
    bearish_reversal_after_raid,
    failed_bullish_continuation,
    failed_bearish_continuation,
    rotational_environment,
    unclear_delivery_environment,
    bullish_forming_bias,
    bearish_forming_bias,
    bullish_monitor_bias,
    bearish_monitor_bias);

// این دو call را فقط اگر definition واقعی‌شان در فایل موجود است نگه دار
// Fallback to generic reversal builders (AfterSweep variants not present)
ICTA_BuildBullishReversal(ev,scenarios[2]);
ICTA_BuildBearishReversal(ev,scenarios[3]);

int best_idx = ICTA_SelectBestScenario(scenarios,ArraySize(scenarios));
int alt_idx = ICTA_SelectRunnerUpScenario(scenarios,ArraySize(scenarios), best_idx);
SICTScenarioHypothesis primary;
SICTScenarioHypothesis secondary;
ICTA_ResetScenario(primary);
ICTA_ResetScenario(secondary);
if(best_idx >= 0)
   primary = scenarios[best_idx];
if(alt_idx >= 0)
   secondary = scenarios[alt_idx];

if(best_idx >= 0)
   best_scenario = scenarios[best_idx];


   // ------------------------------------------------------------------
   // 13) Final scenario resolution
   // ------------------------------------------------------------------
   int    final_dir       = 0;
   bool   narrative_clear = false;
   bool   scenario_valid  = false;
   string scenario_label  = "invalid_setup";
   int    execution_model = SW_EXEC_MODEL_NONE;

   int valid_scenario_count = 0;
   if(bullish_continuation)        valid_scenario_count++;
   if(bearish_continuation)        valid_scenario_count++;
   if(bullish_reversal_after_raid) valid_scenario_count++;
   if(bearish_reversal_after_raid) valid_scenario_count++;

   int forming_scenario_count = 0;
   if(bullish_monitor_bias) forming_scenario_count++;
   if(bearish_monitor_bias) forming_scenario_count++;
   if(bullish_forming_bias) forming_scenario_count++;
   if(bearish_forming_bias) forming_scenario_count++;

   bool has_directional_resolution = false;
   bool has_forming_resolution     = false;

   if(valid_scenario_count > 1)
   {
      scenario_label = "conflicting_valid_scenarios";
      narrative_clear = false;
      scenario_valid = false;
      final_dir = 0;
      execution_model = SW_EXEC_MODEL_NONE;
      out.no_trade_flags |= SW_REASON_DIRECTION_CONFLICT;
   }
   else if(bullish_continuation)
   {
      final_dir = 1;
      narrative_clear = true;
      scenario_valid = true;
      scenario_label = "bullish_continuation_pullback";
      execution_model = SW_EXEC_MODEL_CONTINUATION;
      has_directional_resolution = true;
   }
   else if(bearish_continuation)
   {
      final_dir = -1;
      narrative_clear = true;
      scenario_valid = true;
      scenario_label = "bearish_continuation_pullback";
      execution_model = SW_EXEC_MODEL_CONTINUATION;
      has_directional_resolution = true;
   }
   else if(bullish_reversal_after_raid)
   {
      final_dir = 1;
      narrative_clear = true;
      scenario_valid = true;
      scenario_label = "bullish_reversal_after_sweep";
      execution_model = SW_EXEC_MODEL_REVERSAL_AFTER_RAID;
      has_directional_resolution = true;
   }
   else if(bearish_reversal_after_raid)
   {
      final_dir = -1;
      narrative_clear = true;
      scenario_valid = true;
      scenario_label = "bearish_reversal_after_sweep";
      execution_model = SW_EXEC_MODEL_REVERSAL_AFTER_RAID;
      has_directional_resolution = true;
   }
   else if(forming_scenario_count == 1)
   {
      if(bullish_monitor_bias)
      {
         final_dir = 1;
         narrative_clear = true;
         scenario_valid = false;
         scenario_label = "bullish_monitor_bias";
         execution_model = SW_EXEC_MODEL_CONTINUATION;
         has_directional_resolution = true;
         has_forming_resolution = true;
      }
      else if(bearish_monitor_bias)
      {
         final_dir = -1;
         narrative_clear = true;
         scenario_valid = false;
         scenario_label = "bearish_monitor_bias";
         execution_model = SW_EXEC_MODEL_CONTINUATION;
         has_directional_resolution = true;
         has_forming_resolution = true;
      }
      else if(bullish_forming_bias)
      {
         final_dir = 1;
         narrative_clear = false;
         scenario_valid = false;
         scenario_label = "bullish_forming_bias";
         execution_model = SW_EXEC_MODEL_CONTINUATION;
         has_directional_resolution = true;
         has_forming_resolution = true;
      }
      else if(bearish_forming_bias)
      {
         final_dir = -1;
         narrative_clear = false;
         scenario_valid = false;
         scenario_label = "bearish_forming_bias";
         execution_model = SW_EXEC_MODEL_CONTINUATION;
         has_directional_resolution = true;
         has_forming_resolution = true;
      }
   }
   else if(forming_scenario_count > 1)
   {
      scenario_label = "conflicting_forming_bias";
      narrative_clear = false;
      scenario_valid = false;
      final_dir = 0;
      execution_model = SW_EXEC_MODEL_NONE;
      out.no_trade_flags |= SW_REASON_DIRECTION_CONFLICT;
   }
   else if(rotational_environment)
   {
      scenario_label = "range_rotation_fade";
   }
   else if(major_directional_conflict)
   {
      scenario_label = "major_directional_conflict";
   }
   else if(unclear_delivery_environment)
   {
      scenario_label = "unclear_delivery";
   }
   else if(valuation_opposes_buy || valuation_opposes_sell)
   {
      scenario_label = "opposing_valuation";
   }
   else if(valuation_unclear)
   {
      scenario_label = "unclear_valuation";
   }
   else if(!target_map_clear)
   {
      scenario_label = "unclear_target_side";
   }
   else if(zone_is_midrange_or_weak)
   {
      scenario_label = "weak_or_midrange_zone";
   }
   else if(orderflow_conflict)
   {
      scenario_label = "orderflow_conflict";
   }
   else if(orderflow_is_weak)
   {
      scenario_label = "weak_orderflow";
   }
   else if(!entry_quality_ok)
   {
      scenario_label = "weak_entry_quality";
   }
   else if(entry_late)
   {
      scenario_label = "late_entry";
   }
   else if(entry_invalid)
   {
      scenario_label = "invalid_entry";
   }

   string scenario_reject_reason = "none";

   if(valid_scenario_count > 1)
      scenario_reject_reason = "multiple_valid_directional_scenarios";
   else if(forming_scenario_count > 1)
      scenario_reject_reason = "multiple_forming_directional_biases";
   else if(!has_directional_resolution)
   {
      if(major_directional_conflict)
         scenario_reject_reason = "major_directional_conflict";
      else if(rotational_environment)
         scenario_reject_reason = "rotational_environment";
      else if(unclear_delivery_environment)
         scenario_reject_reason = "unclear_delivery_environment";
      else if(valuation_opposes_buy || valuation_opposes_sell)
         scenario_reject_reason = "opposing_valuation";
      else if(!target_map_clear)
         scenario_reject_reason = "target_map_unclear";
      else if(zone_is_midrange_or_weak)
         scenario_reject_reason = "zone_midrange_or_weak";
      else if(orderflow_conflict)
         scenario_reject_reason = "orderflow_conflict";
      else if(orderflow_is_weak)
         scenario_reject_reason = "orderflow_weak";
      else if(entry_invalid)
         scenario_reject_reason = "entry_invalid";
      else if(!entry_quality_ok)
         scenario_reject_reason = "entry_quality_weak";
      else if(entry_late)
         scenario_reject_reason = "entry_late";
      else if(valuation_unclear)
         scenario_reject_reason = "valuation_unclear";
      else if(final_dir == 0)
         scenario_reject_reason = "no_directional_path_qualified";
   }
   else if(has_forming_resolution)
   {
      if(major_directional_conflict)
         scenario_reject_reason = "major_directional_conflict";
      else if(unclear_delivery_environment)
         scenario_reject_reason = "unclear_delivery_environment";
      else if(zone_is_midrange_or_weak)
         scenario_reject_reason = "zone_midrange_or_weak";
      else if(!target_map_clear)
         scenario_reject_reason = "target_map_unclear";
      else if(valuation_unclear)
         scenario_reject_reason = "valuation_unclear";
      else if(orderflow_is_weak)
         scenario_reject_reason = "orderflow_weak";
      else if(entry_invalid)
         scenario_reject_reason = "entry_invalid";
      else if(!entry_quality_ok)
         scenario_reject_reason = "entry_quality_weak";
      else if(entry_late)
         scenario_reject_reason = "entry_late";
      else
         scenario_reject_reason = "forming_directional_bias";
   }

   // ------------------------------------------------------------------
   // 14) No-trade reasoning flags
   // ------------------------------------------------------------------
   bool no_trade                          = false;
   bool no_trade_due_to_range             = false;
   bool no_trade_due_to_conflict          = false;
   bool no_trade_due_to_weak_zone         = false;
   bool no_trade_due_to_failed_delivery   = false;
   bool no_trade_due_to_late_entry        = false;
   bool no_trade_due_to_invalid_entry     = false;
   bool no_trade_due_to_failed_trend      = false;
   bool no_trade_due_to_missing_context   = false;
   bool no_trade_due_to_valuation         = false;
   bool no_trade_due_to_target_unclear    = false;
   bool no_trade_due_to_session_filter    = false;
   bool no_trade_due_to_pd_model_unclear  = false;
   bool no_trade_due_to_weak_bias         = false;
   bool no_trade_due_to_ambiguity         = false;
   bool no_trade_due_to_invalidation_wide = false;
   bool no_trade_due_to_invalidation_side = false;
   bool invalidation_side_wrong           = false;

   bool execution_ready =
      (scenario_valid &&
       out.valid_setup == 1 &&
       out.direction != 0 &&
       out.setup_state >= 2 &&
       out.entry_price > 0.0 &&
       out.invalidation_reference_price > 0.0 &&
       out.sl_price > 0.0 &&
       out.tp1_price > 0.0 &&
       out.rr_estimate >= 1.8);

   bool allow_soft_pass = execution_ready;

   if(missing_count >= 2)
      allow_soft_pass = false;

   if(out.direction == 0 ||
      out.entry_price <= 0.0 ||
      out.invalidation_reference_price <= 0.0)
   {
      allow_soft_pass = false;
   }

   if(out.entry_price > 0.0 &&
      out.invalidation_reference_price > 0.0 &&
      out.direction != 0)
   {
      if(out.direction > 0 &&
         out.invalidation_reference_price >= out.entry_price)
      {
         invalidation_side_wrong = true;
      }
      else if(out.direction < 0 &&
              out.invalidation_reference_price <= out.entry_price)
      {
         invalidation_side_wrong = true;
      }
   }

   if(invalidation_side_wrong)
   {
      no_trade = true;
      no_trade_due_to_invalidation_side = true;
      out.no_trade_flags |= SW_REASON_INVALIDATION_WRONG_SIDE;

      out.invalidation_valid = 0;
      out.target_valid       = 0;

      out.structural_invalidation_price = 0.0;
      out.execution_invalidation_price  = 0.0;
      out.timing_invalidation_price     = 0.0;

      out.first_objective_price   = 0.0;
      out.main_objective_price    = 0.0;
      out.stretch_objective_price = 0.0;

      out.sl_price    = 0.0;
      out.tp1_price   = 0.0;
      out.tp2_price   = 0.0;
      out.tp3_price   = 0.0;
      out.rr_estimate = 0.0;
   }

   if(!has_ctx || !has_phase || !has_zone || !has_liq)
   {
      no_trade = true;
      no_trade_due_to_missing_context = true;

      if(!has_ctx)   out.no_trade_flags |= SW_REASON_CTX_MISSING;
      if(!has_phase) out.no_trade_flags |= SW_REASON_PHASE_MISSING;
      if(!has_zone)  out.no_trade_flags |= SW_REASON_ZONE_MISSING;
      if(!has_liq)   out.no_trade_flags |= SW_REASON_LIQUIDITY_MISSING;
   }

   if(structural_dir == 0 || structural_conf < 50.0)
   {
      if(!allow_soft_pass)
      {
         no_trade = true;
         no_trade_due_to_weak_bias = true;
      }

      out.no_trade_flags |= SW_REASON_WEAK_BIAS;
      out.ambiguity_score += allow_soft_pass ? 3.0 : 8.0;
   }

   if(rotational_environment)
   {
      if(!(allow_soft_pass && out.rr_estimate >= 2.0))
      {
         no_trade = true;
         no_trade_due_to_range = true;
      }
      else
      {
         out.ambiguity_score += 12.0;
      }
   }

   if(major_directional_conflict)
   {
      out.no_trade_flags |= SW_REASON_DIRECTION_CONFLICT;

      if(!allow_soft_pass)
      {
         no_trade = true;
         no_trade_due_to_conflict = true;
      }
      else
      {
         out.ambiguity_score += 12.0;
      }
   }
   else if(soft_directional_conflict)
   {
      out.ambiguity_score += allow_soft_pass ? 5.0 : 10.0;
   }

   if(!zone_is_actionable)
   {
      if(!allow_soft_pass)
      {
         no_trade = true;
         no_trade_due_to_weak_zone = true;
      }

      out.no_trade_flags |= SW_REASON_WEAK_ZONE;
      out.ambiguity_score += allow_soft_pass ? 10.0 : 14.0;
   }
   else if(zone_is_midrange_or_weak)
   {
      if(!allow_soft_pass && !scenario_valid)
      {
         no_trade = true;
         no_trade_due_to_weak_zone = true;
      }

      out.no_trade_flags |= SW_REASON_WEAK_ZONE;
      out.ambiguity_score += allow_soft_pass ? 5.0 : 9.0;
   }

   if(liquidity_trap_risk_high)
   {
      no_trade = true;
      no_trade_due_to_failed_delivery = true;
      out.no_trade_flags |= SW_REASON_WEAK_SWEEP;
   }
   else if(raid_without_delivery)
   {
      if(!allow_soft_pass)
      {
         no_trade = true;
         no_trade_due_to_failed_delivery = true;
      }

      out.no_trade_flags |= SW_REASON_WEAK_SWEEP;
      out.ambiguity_score += allow_soft_pass ? 6.0 : 11.0;
   }

   if(entry_late)
   {
      if(!(allow_soft_pass && out.rr_estimate >= 2.0))
      {
         no_trade = true;
         no_trade_due_to_late_entry = true;
      }

      out.no_trade_flags |= SW_REASON_LATE_ENTRY;
      out.ambiguity_score += allow_soft_pass ? 6.0 : 10.0;
   }

   if(entry_invalid)
   {
      no_trade = true;
      no_trade_due_to_invalid_entry = true;
      out.no_trade_flags |= SW_REASON_WEAK_TRIGGER;
   }

   if(!entry_quality_ok && has_entry)
   {
      if(!allow_soft_pass)
         no_trade = true;

      out.no_trade_flags |= SW_REASON_WEAK_TRIGGER;
      out.ambiguity_score += allow_soft_pass ? 5.0 : 9.0;
   }

   if(failed_bullish_continuation || failed_bearish_continuation)
   {
      if(!allow_soft_pass && !scenario_valid)
      {
         no_trade = true;
         no_trade_due_to_failed_trend = true;
      }

      out.ambiguity_score += allow_soft_pass ? 5.0 : 9.0;
   }

   if(valuation_opposes_buy || valuation_opposes_sell)
   {
      no_trade = true;
      no_trade_due_to_valuation = true;
   }
   else if(valuation_unclear)
   {
      if(!allow_soft_pass && !scenario_valid)
      {
         no_trade = true;
         no_trade_due_to_valuation = true;
      }

      out.ambiguity_score += allow_soft_pass ? 4.0 : 7.0;
   }

   if(!target_map_clear)
   {
      no_trade = true;
      no_trade_due_to_target_unclear = true;
      out.no_trade_flags |= SW_REASON_TARGET_UNCLEAR;
   }
   else if(!target_side_aligned)
   {
      if(!allow_soft_pass && !scenario_valid)
      {
         no_trade = true;
         no_trade_due_to_target_unclear = true;
      }

      out.no_trade_flags |= SW_REASON_TARGET_UNCLEAR;
      out.ambiguity_score += allow_soft_pass ? 5.0 : 9.0;
   }

   if(session_avoid)
   {
      no_trade = true;
      no_trade_due_to_session_filter = true;
      out.no_trade_flags |= SW_REASON_SESSION_FILTER;
   }

   if(zone_is_actionable && !pd_model_clear)
   {
      if(!allow_soft_pass && !scenario_valid)
      {
         no_trade = true;
         no_trade_due_to_pd_model_unclear = true;
      }

      out.no_trade_flags |= SW_REASON_PD_MODEL_UNCLEAR;
      out.ambiguity_score += allow_soft_pass ? 4.0 : 7.0;
   }

   if(orderflow_conflict)
   {
      out.no_trade_flags |= SW_REASON_WEAK_ORDERFLOW;

      if(!allow_soft_pass && !scenario_valid)
         no_trade = true;

      out.ambiguity_score += allow_soft_pass ? 6.0 : 11.0;
   }
   else if(orderflow_is_weak)
   {
      out.no_trade_flags |= SW_REASON_WEAK_ORDERFLOW;
      out.ambiguity_score += allow_soft_pass ? 4.0 : 7.0;
   }

   if(out.direction == 0 ||
      out.entry_price <= 0.0 ||
      out.invalidation_reference_price <= 0.0)
   {
      no_trade = true;
   }

   if((out.sl_price <= 0.0 || out.tp1_price <= 0.0 || out.rr_estimate <= 0.0) && !allow_soft_pass)
   {
      no_trade = true;
   }

   double ambiguity_hard_limit = allow_soft_pass ? 65.0 : 55.0;
   double ambiguity_soft_limit = allow_soft_pass ? 50.0 : 40.0;

   if(out.ambiguity_score >= ambiguity_hard_limit || missing_count >= 3)
   {
      no_trade = true;
      no_trade_due_to_ambiguity = true;
      out.no_trade_flags |= SW_REASON_AMBIGUOUS_ENVIRONMENT;
   }
   else if(out.ambiguity_score >= ambiguity_soft_limit)
   {
      out.no_trade_flags |= SW_REASON_AMBIGUOUS_ENVIRONMENT;

      if(!allow_soft_pass && !scenario_valid)
      {
         no_trade = true;
         no_trade_due_to_ambiguity = true;
      }
   }

   // ------------------------------------------------------------------
   // 15) Price plan
   // ------------------------------------------------------------------
   if(has_entry)
   {
      out.aggressive_entry_price       = landing.entry.aggressive_entry_price;
      out.balanced_entry_price         = landing.entry.balanced_entry_price;
      out.conservative_entry_price     = landing.entry.conservative_entry_price;
      out.invalidation_reference_price = landing.entry.invalidation_reference_price;

      if(landing.entry.pattern_label != "")
      {
         out.execution_narrative += " Entry pattern: " + landing.entry.pattern_label + ".";
      }
      if(landing.entry.pattern_rationale != "")
      {
         out.execution_narrative += " " + landing.entry.pattern_rationale;
      }
      if(landing.entry.management_note != "")
      {
         out.execution_narrative += " " + landing.entry.management_note;
      }

      if(execution_model == SW_EXEC_MODEL_CONTINUATION)
      {
         if(out.balanced_entry_price > 0.0)
            out.entry_price = out.balanced_entry_price;
         else if(out.aggressive_entry_price > 0.0)
            out.entry_price = out.aggressive_entry_price;
         else if(out.conservative_entry_price > 0.0)
            out.entry_price = out.conservative_entry_price;
      }
      else if(execution_model == SW_EXEC_MODEL_REVERSAL_AFTER_RAID)
      {
         if(out.conservative_entry_price > 0.0)
            out.entry_price = out.conservative_entry_price;
         else if(out.balanced_entry_price > 0.0)
            out.entry_price = out.balanced_entry_price;
         else if(out.aggressive_entry_price > 0.0)
            out.entry_price = out.aggressive_entry_price;
      }
      else
      {
         if(out.balanced_entry_price > 0.0)
            out.entry_price = out.balanced_entry_price;
         else if(out.aggressive_entry_price > 0.0)
            out.entry_price = out.aggressive_entry_price;
         else if(out.conservative_entry_price > 0.0)
            out.entry_price = out.conservative_entry_price;
      }

      if(out.entry_price <= 0.0)
      {
         if(out.balanced_entry_price > 0.0)
            out.entry_price = out.balanced_entry_price;
         else if(out.aggressive_entry_price > 0.0)
            out.entry_price = out.aggressive_entry_price;
         else if(out.conservative_entry_price > 0.0)
            out.entry_price = out.conservative_entry_price;
      }
   }

   // ------------------------------------------------------------------
   // 16) Setup classification
   // ------------------------------------------------------------------
   out.direction       = final_dir;
   out.execution_model = execution_model;
   out.target_side     = draw_on_liquidity_side;

   bool has_direction   = (out.direction != 0);
   bool has_zone_edge   = (zone_is_actionable && !zone_is_midrange_or_weak);
   bool has_clear_story = (!major_directional_conflict && has_direction);

   bool invalidation_side_ok = (!invalidation_side_wrong);

   bool has_price_plan =
      (out.entry_price > 0.0 &&
       out.invalidation_reference_price > 0.0 &&
       invalidation_side_ok);

   bool directional_scenario_ready =
      (bullish_continuation ||
       bearish_continuation ||
       bullish_reversal_after_raid ||
       bearish_reversal_after_raid);

   bool directional_bias_present =
      (bullish_monitor_bias ||
       bearish_monitor_bias ||
       bullish_forming_bias ||
       bearish_forming_bias);

   bool thesis_valid =
      (!no_trade_due_to_missing_context &&
       !no_trade_due_to_conflict &&
       !no_trade_due_to_invalidation_side &&
       has_direction &&
       has_clear_story &&
       (directional_scenario_ready || directional_bias_present));

   bool idea_valid =
      (thesis_valid &&
       !no_trade_due_to_failed_trend &&
       !no_trade_due_to_ambiguity &&
       !no_trade_due_to_valuation &&
       !no_trade_due_to_target_unclear &&
       !no_trade_due_to_session_filter &&
       !no_trade_due_to_invalidation_side &&
       !rotational_environment &&
       (has_zone_edge || zone_is_actionable || directional_bias_present));

   bool executable_now =
      (idea_valid &&
       scenario_valid &&
       narrative_clear &&
       has_entry &&
       entry_ready &&
       entry_quality_ok &&
       has_price_plan &&
       !entry_late &&
       !entry_invalid &&
       !no_trade_due_to_failed_delivery &&
       !no_trade_due_to_invalidation_side);

   bool monitor_only =
      (idea_valid &&
       !executable_now &&
       !entry_invalid &&
       !entry_late &&
       !no_trade_due_to_invalidation_side &&
       (bullish_monitor_bias || bearish_monitor_bias ||
        entry_early || !entry_ready || !has_price_plan || !entry_quality_ok || soft_directional_conflict));

   bool forming_only =
      (thesis_valid &&
       !idea_valid &&
       !entry_invalid &&
       !entry_late &&
       !no_trade_due_to_invalidation_side &&
       (bullish_forming_bias || bearish_forming_bias ||
        entry_early || !has_entry || !has_price_plan || zone_is_midrange_or_weak || !pd_model_clear || rotational_environment));

   bool potential_only =
      (!thesis_valid &&
       !scenario_valid &&
       !no_trade_due_to_invalidation_side &&
       (structure_clear || liquidity_event_valid || zone_is_actionable) &&
       !major_directional_conflict);

   bool missed_trade =
      (idea_valid &&
       entry_late);

   out.valid_setup =
      (!no_trade_due_to_invalidation_side &&
       (idea_valid || executable_now || monitor_only || forming_only));

   if(no_trade_due_to_invalidation_side)
      out.setup_state = SW_SETUP_STATE_INVALID;
   else if(executable_now)
      out.setup_state = SW_SETUP_STATE_READY;
   else if(entry_triggered && idea_valid)
      out.setup_state = SW_SETUP_STATE_TRIGGERED;
   else if(missed_trade)
      out.setup_state = SW_SETUP_STATE_MISSED;
   else if(monitor_only)
      out.setup_state = SW_SETUP_STATE_MONITOR;
   else if(forming_only)
      out.setup_state = SW_SETUP_STATE_FORMING;
   else if(potential_only)
      out.setup_state = SW_SETUP_STATE_POTENTIAL;
   else
      out.setup_state = SW_SETUP_STATE_INVALID;

   // ------------------------------------------------------------------
   // 17) Archetype classification
   // ------------------------------------------------------------------
   if(bullish_continuation)
   {
      out.setup_archetype = liquidity_is_raid
         ? SW_ARCHETYPE_CONTINUATION_RECLAIM
         : SW_ARCHETYPE_CONTINUATION_PULLBACK;
      out.archetype_label = liquidity_is_raid
         ? "continuation_reclaim"
         : "continuation_pullback";
   }
   else if(bearish_continuation)
   {
      out.setup_archetype = liquidity_is_raid
         ? SW_ARCHETYPE_CONTINUATION_RECLAIM
         : SW_ARCHETYPE_CONTINUATION_PULLBACK;
      out.archetype_label = liquidity_is_raid
         ? "continuation_reclaim"
         : "continuation_pullback";
   }
   else if(bullish_reversal_after_raid || bearish_reversal_after_raid)
   {
      if(has_liq && landing.liquidity.displacement_strength_percent >= 75.0)
      {
         out.setup_archetype = SW_ARCHETYPE_REVERSAL_AFTER_DISPLACEMENT;
         out.archetype_label = "reversal_after_displacement";
      }
      else
      {
         out.setup_archetype = SW_ARCHETYPE_REVERSAL_AFTER_SWEEP;
         out.archetype_label = "reversal_after_sweep";
      }
   }
   else if(rotational_environment)
   {
      out.setup_archetype = SW_ARCHETYPE_ROTATION_FADE;
      out.archetype_label = "rotation_fade";
   }
   else if(failed_bullish_continuation || failed_bearish_continuation)
   {
      out.setup_archetype = SW_ARCHETYPE_FAILED_AUCTION_FADE;
      out.archetype_label = "failed_auction_fade";
   }
   else if(potential_only || forming_only || unclear_delivery_environment || soft_directional_conflict)
   {
      out.setup_archetype = SW_ARCHETYPE_UNCLEAR;
      out.archetype_label = "unclear";
   }

   bool log_invalidation_side_error = false;

   // ------------------------------------------------------------------
   // 18) SL / TP / RR map + layered objectives/invalidation
   // ------------------------------------------------------------------
   out.sl_price    = 0.0;
   out.tp1_price   = 0.0;
   out.tp2_price   = 0.0;
   out.tp3_price   = 0.0;
   out.rr_estimate = 0.0;

   if(out.entry_price > 0.0 &&
      out.invalidation_reference_price > 0.0 &&
      out.direction != 0)
   {
      if(out.direction > 0 &&
         out.invalidation_reference_price >= out.entry_price)
      {
         invalidation_side_ok = false;
      }

      if(out.direction < 0 &&
         out.invalidation_reference_price <= out.entry_price)
      {
         invalidation_side_ok = false;
      }
   }

   if(!invalidation_side_ok)
   {
      no_trade = true;
      no_trade_due_to_invalidation_side = true;
      out.no_trade_flags |= SW_REASON_INVALIDATION_WRONG_SIDE;

      out.invalidation_valid = 0;
      out.target_valid       = 0;

      out.structural_invalidation_price = 0.0;
      out.execution_invalidation_price  = 0.0;
      out.timing_invalidation_price     = 0.0;

      out.first_objective_price   = 0.0;
      out.main_objective_price    = 0.0;
      out.stretch_objective_price = 0.0;

      out.sl_price    = 0.0;
      out.tp1_price   = 0.0;
      out.tp2_price   = 0.0;
      out.tp3_price   = 0.0;
      out.rr_estimate = 0.0;

      out.valid_setup = false;
      out.setup_state = SW_SETUP_STATE_INVALID;

      log_invalidation_side_error = true;
   }
   else if(out.entry_price > 0.0 &&
           out.invalidation_reference_price > 0.0 &&
           out.direction != 0)
   {
      string invalidation_note = "";
      ResolveLayeredInvalidationPlan(landing,
                                     out.direction,
                                     out.setup_state,
                                     out.entry_price,
                                     out.invalidation_reference_price,
                                     out.structural_invalidation_price,
                                     out.execution_invalidation_price,
                                     out.timing_invalidation_price,
                                     invalidation_note);

      if(out.structural_invalidation_price > 0.0 ||
         out.execution_invalidation_price > 0.0 ||
         out.timing_invalidation_price > 0.0)
      {
         out.sl_price = out.structural_invalidation_price;
         out.invalidation_valid = 1;
      }
      else
      {
         out.sl_price = 0.0;
         out.invalidation_valid = 0;
      }

      double risk_distance = MathAbs(out.entry_price - out.sl_price);

      if(risk_distance > 0.0)
      {
         double rr1 = 1.5;
         double rr2 = 2.5;
         double rr3 = 4.0;

         if(out.execution_model == SW_EXEC_MODEL_REVERSAL_AFTER_RAID)
         {
            rr1 = 2.0;
            rr2 = 3.0;
            rr3 = 5.0;
            out.rr_estimate = 3.0;
         }
         else
         {
            out.rr_estimate = 2.5;
         }

         if(out.setup_state == SW_SETUP_STATE_MONITOR ||
            out.setup_state == SW_SETUP_STATE_FORMING)
         {
            out.rr_estimate = MathMax(out.rr_estimate, 1.5);
         }

         if(out.direction > 0)
         {
            out.first_objective_price   = out.entry_price + risk_distance * rr1;
            out.main_objective_price    = out.entry_price + risk_distance * rr2;
            out.stretch_objective_price = out.entry_price + risk_distance * rr3;
         }
         else
         {
            out.first_objective_price   = out.entry_price - risk_distance * rr1;
            out.main_objective_price    = out.entry_price - risk_distance * rr2;
            out.stretch_objective_price = out.entry_price - risk_distance * rr3;
         }

         out.tp1_price = out.first_objective_price;
         out.tp2_price = out.main_objective_price;
         out.tp3_price = out.stretch_objective_price;
         out.target_valid = 1;

         if(out.direction > 0)
         {
            out.risk_narrative =
               "Management: protect the trade below the structural invalidation band and only scale toward the first objective if price holds above the entry and the structure remains intact.";
         }
         else
         {
            out.risk_narrative =
               "Management: protect the trade above the structural invalidation band and only scale toward the first objective if price holds below the entry and the structure remains intact.";
         }

         out.risk_narrative += " ICT invalidation stack: structural=" + DoubleToString(out.structural_invalidation_price,5) +
                                ", execution=" + DoubleToString(out.execution_invalidation_price,5) +
                                ", timing=" + DoubleToString(out.timing_invalidation_price,5) + ".";

         if(out.setup_state == SW_SETUP_STATE_MONITOR || out.setup_state == SW_SETUP_STATE_FORMING)
            out.risk_narrative += " The setup is still developing, so keep the invalidation band tight and avoid overcommitting.";
         else if(out.setup_state == SW_SETUP_STATE_READY || out.setup_state == SW_SETUP_STATE_TRIGGERED)
            out.risk_narrative += " The setup is live, so the invalidation band should be defended aggressively.";

         if(risk_distance > 0.0 && out.invalidation_reference_price > 0.0)
         {
            double raw_distance = MathAbs(out.entry_price - out.invalidation_reference_price);
            if(risk_distance > raw_distance * 1.30)
            {
               no_trade = true;
               no_trade_due_to_invalidation_wide = true;
               out.no_trade_flags |= SW_REASON_INVALIDATION_TOO_WIDE;
            }
         }
      }
   }

   if(out.setup_state == SW_SETUP_STATE_INVALID)
      out.rr_estimate = 0.0;

   
   // ------------------------------------------------------------------
   // 19) Failure mode resolution (refined / secur-aware)
   // ------------------------------------------------------------------
   bool strong_setup_live =
      (out.setup_state == SW_SETUP_STATE_READY ||
       out.setup_state == SW_SETUP_STATE_TRIGGERED);

   bool monitorable_setup_live =
      (out.setup_state == SW_SETUP_STATE_MONITOR ||
       out.setup_state == SW_SETUP_STATE_FORMING);

   bool soft_pass_context =
      (scenario_valid &&
       out.direction != 0 &&
       out.execution_confidence >= 55.0 &&
       out.structural_confidence >= 55.0);

   out.failure_mode  = SW_FAILURE_NONE;
   out.failure_label = "none";

   if(no_trade_due_to_invalidation_side)
   {
      out.failure_mode  = SW_FAILURE_INVALIDATION_WRONG_SIDE;
      out.failure_label = "invalidation_wrong_side";
   }
   else if(major_directional_conflict &&
           !strong_setup_live)
   {
      out.failure_mode  = SW_FAILURE_DIRECTION_CONFLICT;
      out.failure_label = "direction_conflict";
   }
   else if((!has_ctx || structural_dir == 0 || structural_conf < 50.0) &&
           !soft_pass_context)
   {
      out.failure_mode  = SW_FAILURE_WEAK_STRUCTURE;
      out.failure_label = "weak_structure";
   }
   else if((liquidity_trap_risk_high ||
            (raid_without_delivery && !scenario_valid)) &&
           !monitorable_setup_live)
   {
      out.failure_mode  = SW_FAILURE_WEAK_LIQUIDITY_EVENT;
      out.failure_label = "weak_liquidity_event";
   }
   else if((!zone_is_actionable ||
            (zone_is_midrange_or_weak && !scenario_valid)) &&
           !monitorable_setup_live)
   {
      out.failure_mode  = SW_FAILURE_WEAK_ZONE_QUALITY;
      out.failure_label = "weak_zone_quality";
   }
   else if(orderflow_conflict &&
           !scenario_valid &&
           !monitorable_setup_live)
   {
      out.failure_mode  = SW_FAILURE_WEAK_ORDERFLOW;
      out.failure_label = "weak_orderflow";
   }
   else if(entry_invalid)
   {
      out.failure_mode  = SW_FAILURE_WEAK_ENTRY_TRIGGER;
      out.failure_label = "weak_entry_trigger";
   }
   else if(entry_late &&
           !scenario_valid)
   {
      out.failure_mode  = SW_FAILURE_LATE_ENTRY;
      out.failure_label = "late_entry";
   }
   else if(rotational_environment &&
           !scenario_valid)
   {
      out.failure_mode  = SW_FAILURE_AMBIGUOUS_ENVIRONMENT;
      out.failure_label = "ambiguous_environment";
   }
   else if(no_trade_due_to_invalidation_wide &&
           !strong_setup_live)
   {
      out.failure_mode  = SW_FAILURE_INVALIDATION_TOO_WIDE;
      out.failure_label = "invalidation_too_wide";
   }
   else if(unclear_delivery_environment &&
           !scenario_valid &&
           !monitorable_setup_live)
   {
      out.failure_mode  = SW_FAILURE_POST_SWEEP_EXHAUSTION;
      out.failure_label = "post_sweep_exhaustion";
   }
   else if(no_trade &&
           !scenario_valid &&
           !soft_pass_context)
   {
      out.failure_mode  = SW_FAILURE_AMBIGUOUS_ENVIRONMENT;
      out.failure_label = "ambiguous_environment";
   }

   // ------------------------------------------------------------------
   // 20) Legacy score mapping (stabilized / nonlinear-friendly)
   // ------------------------------------------------------------------
   out.structural_score = ICTA_Clamp01_100(structural_conf);

   if(has_liq)
   {
      if((delivery_bullish || delivery_bearish) &&
         liquidity_event_valid &&
         !liquidity_trap_risk_high)
      {
         out.liquidity_score = 82.0;
         if(liquidity_is_raid && scenario_valid)
            out.liquidity_score = 86.0;
      }
      else if(liquidity_is_raid && raid_without_delivery)
      {
         out.liquidity_score = scenario_valid ? 42.0 : 32.0;
      }
      else if(liquidity_is_raid)
      {
         out.liquidity_score = scenario_valid ? 64.0 : 58.0;
      }
      else
      {
         out.liquidity_score = 40.0;
      }
   }
   else
   {
      out.liquidity_score = 20.0;
   }

   if(has_of)
   {
      if(orderflow_conflict)
      {
         out.orderflow_score = scenario_valid ? 48.0 : 35.0;
      }
      else if(orderflow_is_weak)
      {
         out.orderflow_score = scenario_valid ? 54.0 : 48.0;
      }
      else if((out.direction > 0 && orderflow_confirms_buy) ||
              (out.direction < 0 && orderflow_confirms_sell))
      {
         out.orderflow_score = 78.0;
         if(strong_setup_live)
            out.orderflow_score = 82.0;
      }
      else
      {
         out.orderflow_score = 55.0;
      }
   }
   else
   {
      out.orderflow_score = 30.0;
   }

   if(has_entry)
   {
      if(out.setup_state == SW_SETUP_STATE_READY)
         out.entry_score = 82.0;
      else if(out.setup_state == SW_SETUP_STATE_TRIGGERED)
         out.entry_score = 86.0;
      else if(out.setup_state == SW_SETUP_STATE_MONITOR)
         out.entry_score = 60.0;
      else if(out.setup_state == SW_SETUP_STATE_FORMING)
         out.entry_score = 50.0;
      else if(out.setup_state == SW_SETUP_STATE_POTENTIAL)
         out.entry_score = 42.0;
      else if(out.setup_state == SW_SETUP_STATE_MISSED)
         out.entry_score = 30.0;
      else if(entry_invalid)
         out.entry_score = 20.0;
      else if(entry_early)
         out.entry_score = 45.0;
      else
         out.entry_score = 40.0;
   }
   else
   {
      out.entry_score = 20.0;
   }

   out.tactical_score =
      ICTA_Clamp01_100(
         out.liquidity_score * 0.35 +
         out.orderflow_score * 0.25 +
         out.entry_score     * 0.40
      );

   // ------------------------------------------------------------------
   // 21) Agreement / conflict (decomposed with soft bias tolerance)
   // ------------------------------------------------------------------
   out.agreement_score = 0.0;
   out.conflict_score  = 0.0;

   if(structure_bullish && phase_dir > 0) out.agreement_score += 15.0;
   if(structure_bearish && phase_dir < 0) out.agreement_score += 15.0;

   if(structure_bullish && zone_supports_buy)  out.agreement_score += 15.0;
   if(structure_bearish && zone_supports_sell) out.agreement_score += 15.0;

   if((valuation_supports_buy && out.direction > 0) ||
      (valuation_supports_sell && out.direction < 0))
   {
      out.agreement_score += 15.0;
   }
   else if(valuation_neutral && out.direction != 0)
   {
      out.agreement_score += 7.0;
   }

   if(delivery_bullish && out.direction > 0) out.agreement_score += 15.0;
   if(delivery_bearish && out.direction < 0) out.agreement_score += 15.0;

   if(target_side_aligned) out.agreement_score += 10.0;

   if((out.direction > 0 && orderflow_confirms_buy) ||
      (out.direction < 0 && orderflow_confirms_sell))
   {
      out.agreement_score += 15.0;
   }

   if(out.setup_state == SW_SETUP_STATE_READY)
      out.agreement_score += 15.0;
   else if(out.setup_state == SW_SETUP_STATE_TRIGGERED)
      out.agreement_score += 16.0;
   else if(out.setup_state == SW_SETUP_STATE_MONITOR)
      out.agreement_score += 8.0;
   else if(out.setup_state == SW_SETUP_STATE_FORMING)
      out.agreement_score += 5.0;

   if(major_directional_conflict) out.conflict_score += 25.0;
   else if(soft_directional_conflict) out.conflict_score += 12.0;

   if(zone_conflicts_with_bias)             out.conflict_score += 15.0;
   if(orderflow_conflict)                   out.conflict_score += 15.0;
   if(raid_without_delivery)                out.conflict_score += scenario_valid ? 10.0 : 15.0;
   if(phase_warns_reversal)                 out.conflict_score += 10.0;
   if(valuation_unclear)                    out.conflict_score += 5.0;
   if(valuation_opposes_buy ||
      valuation_opposes_sell)               out.conflict_score += 12.0;
   if(!target_map_clear)                    out.conflict_score += 10.0;
   if(liquidity_trap_risk_high)             out.conflict_score += 10.0;
   if(missing_count >= 2)                   out.conflict_score += 10.0;
   if(missing_count >= 4)                   out.conflict_score += 6.0;

   out.agreement_score = ICTA_Clamp01_100(out.agreement_score);
   out.conflict_score  = ICTA_Clamp01_100(out.conflict_score);

   out.expected_path_cleanliness =
      out.target_quality_score * 0.50 +
      (100.0 - out.conflict_score) * 0.25 +
      zone_clarity * 0.15 +
      zone_confluence * 0.10;

   out.expected_path_cleanliness = ICTA_Clamp01_100(out.expected_path_cleanliness);

   out.target_confidence =
      ICTA_Clamp01_100(
         out.target_quality_score * 0.60 +
         out.expected_path_cleanliness * 0.40
      );

   // ------------------------------------------------------------------
   // 22) Risk / conviction / readiness + decomposition (smart-gated)
   // ------------------------------------------------------------------
   if(out.timing_confidence <= 0.0)
      out.timing_confidence = out.timing_quality_score;

   if(out.target_confidence <= 0.0)
      out.target_confidence = out.target_quality_score;

   out.conviction =
      out.structural_confidence * 0.28 +
      out.liquidity_confidence  * 0.22 +
      out.execution_confidence  * 0.22 +
      out.timing_confidence     * 0.14 +
      out.target_confidence     * 0.14;

   out.risk =
      (100.0 - out.structural_confidence) * 0.20 +
      (100.0 - out.liquidity_confidence)  * 0.20 +
      (100.0 - out.execution_confidence)  * 0.20 +
      (100.0 - out.timing_confidence)     * 0.15 +
      (100.0 - out.target_confidence)     * 0.10 +
      out.conflict_score                  * 0.15;

   if(structure_clear)              out.conviction += 4.0;
   if(target_side_aligned)          out.conviction += 4.0;
   if(entry_ready)                  out.conviction += 3.0;
   if(entry_triggered)              out.conviction += 4.0;

   if(orderflow_conflict)         { out.conviction -= 10.0; out.risk += 10.0; }
   if(entry_late)                 { out.conviction -=  6.0; out.risk += 10.0; }
   if(liquidity_trap_risk_high)   { out.conviction -=  8.0; out.risk += 10.0; }
   if(valuation_unclear)          { out.conviction -=  4.0; out.risk +=  4.0; }
   if(valuation_opposes_buy ||
      valuation_opposes_sell)     { out.conviction -= 10.0; out.risk += 10.0; }
   if(!target_map_clear)          { out.conviction -=  8.0; out.risk +=  8.0; }
   if(soft_directional_conflict)  { out.conviction -=  5.0; out.risk +=  6.0; }
   if(major_directional_conflict) { out.conviction -= 12.0; out.risk += 12.0; }

   if(strong_setup_live && scenario_valid)
   {
      out.conviction += 4.0;
      out.risk -= 3.0;
   }
   else if(monitorable_setup_live && scenario_valid)
   {
      out.conviction += 2.0;
      out.risk -= 1.0;
   }

   out.ambiguity_score =
      ICTA_Clamp01_100(
         out.ambiguity_score * 0.55 +
         out.conflict_score * 0.25 +
         (MathMin(100.0, missing_count * 18.0)) * 0.20
      );

   out.narrative_stability_score =
      ICTA_Clamp01_100(100.0 - out.ambiguity_score);

   out.conviction = ICTA_Clamp01_100(out.conviction);
   out.risk       = ICTA_Clamp01_100(out.risk);

   if(out.setup_state == SW_SETUP_STATE_READY)
      out.readiness = 82.0;
   else if(out.setup_state == SW_SETUP_STATE_TRIGGERED)
      out.readiness = 88.0;
   else if(out.setup_state == SW_SETUP_STATE_MONITOR)
      out.readiness = 60.0;
   else if(out.setup_state == SW_SETUP_STATE_FORMING)
      out.readiness = 48.0;
   else if(out.setup_state == SW_SETUP_STATE_POTENTIAL)
      out.readiness = 36.0;
   else if(out.setup_state == SW_SETUP_STATE_MISSED)
      out.readiness = 30.0;
   else
      out.readiness = 22.0;

   if(scenario_valid && out.direction != 0)
      out.readiness = ICTA_Clamp01_100(out.readiness + 2.0);

   // ------------------------------------------------------------------
   // 23) Auxiliary compatibility fields
   // ------------------------------------------------------------------
   out.liquidity_risk = ICTA_Clamp01_100(100.0 - out.liquidity_score);
   out.orderflow_risk = ICTA_Clamp01_100(100.0 - out.orderflow_score);
   out.entry_risk     = ICTA_Clamp01_100(100.0 - out.entry_score);

   out.total_risk =
      ICTA_Clamp01_100(
         out.liquidity_risk * 0.30 +
         out.orderflow_risk * 0.25 +
         out.entry_risk     * 0.20 +
         out.risk           * 0.25
      );

   // ------------------------------------------------------------------
   // 24) Segmented narrative + final text (more machine-usable)
   // ------------------------------------------------------------------
   {
      bool ambiguity_high = false;
      if(best_idx >= 0 && alt_idx >= 0)
      {
         int gap = primary.dominance_score - secondary.dominance_score;
         ambiguity_high = (gap <= 8);
      }

   out.direction = final_dir;

   if(primary.label == "bullish_continuation")
   {
      out.setup_archetype = SW_ARCHETYPE_CONTINUATION;
   }
   else if(primary.label == "bearish_continuation")
   {
      out.setup_archetype = SW_ARCHETYPE_CONTINUATION;
   }
   else if(primary.label == "bullish_reversal" || primary.label == "bearish_reversal")
   {
      out.setup_archetype = SW_ARCHETYPE_REVERSAL;
   }
   else
   {
      out.setup_archetype = SW_ARCHETYPE_ROTATIONAL;
   }

   bool preserve_tradeable_state = (
      out.setup_state == SW_SETUP_STATE_READY ||
      out.setup_state == SW_SETUP_STATE_TRIGGERED ||
      out.setup_state == SW_SETUP_STATE_MONITOR ||
      out.setup_state == SW_SETUP_STATE_FORMING ||
      out.setup_state == SW_SETUP_STATE_POTENTIAL
   );

   if(!primary.scenario_valid)
   {
      if(!preserve_tradeable_state)
      {
         out.valid_setup = false;
         out.setup_state = SW_SETUP_STATE_INVALID;
      }
      else
      {
         out.valid_setup = true;
      }
   }
   else if(primary.execution_fit >= 75 && primary.confirmability_score >= 60)
   {
   out.valid_setup = true;
   out.setup_state = SW_SETUP_STATE_TRIGGERED;
   }
   else if(primary.execution_fit >= 60)
   {
   out.valid_setup = true;
   out.setup_state = SW_SETUP_STATE_READY;
   }
   else if(primary.execution_fit >= 40)
   {
      out.scenario_label = primary.label;
   }
   else if(out.scenario_label == "")
   {
      out.scenario_label = primary.label;
   }

   out.agreement_score = ICTA_Clamp100(
      (primary.support_score + primary.coherence_score + primary.confirmability_score) / 3
   );

   out.conflict_score = ICTA_Clamp100(
      (primary.contradiction_score + primary.fragility_score +
       (ambiguity_high ? 15 : 0)) / 2
   );

   out.conviction = ICTA_Clamp100(
      (primary.dominance_score * 45 +
       primary.confirmability_score * 20 +
       primary.coherence_score * 20 +
       primary.execution_fit * 15) / 100
   );

   out.risk = ICTA_Clamp100(
      (primary.fragility_score * 35 +
       primary.contradiction_score * 25 +
       primary.invalidation_cost * 25 +
       (ambiguity_high ? 15 : 0)) / 100
   );

   out.structural_confidence = ICTA_Clamp100(primary.support_score);
   out.liquidity_confidence  = ICTA_Clamp100((primary.support_score + primary.coherence_score) / 2);
   out.execution_confidence  = ICTA_Clamp100(primary.execution_fit);
   out.timing_confidence     = ICTA_Clamp100(primary.confirmability_score);
   out.target_confidence     = ICTA_Clamp100(primary.coherence_score);

   if(!primary.scenario_valid)
   {
      if(preserve_tradeable_state && out.failure_mode == SW_FAILURE_NONE)
      {
         out.failure_mode = SW_FAILURE_NONE;
      }
      else if(out.failure_mode == SW_FAILURE_NONE)
      {
         out.failure_mode = SW_FAILURE_NO_TRADE;
      }
   }
   else if(ambiguity_high)
   {
      out.failure_mode = SW_FAILURE_AMBIGUOUS_ENVIRONMENT;
   }
   else if(primary.fragility_score >= 70)
   {
      out.failure_mode = SW_FAILURE_WEAK_STRUCTURE;
   }
   else if(primary.execution_fit < 35)
   {
      out.failure_mode = SW_FAILURE_ENTRY_INVALID;
   }
   else if(out.failure_mode == SW_FAILURE_NONE)
   {
      out.failure_mode = SW_FAILURE_NONE;
   }

   out.scenario_label = primary.label;

   string alt_label = (secondary.active ? secondary.label : "none");

   out.narrative_text =
      "Primary=" + primary.label +
      " | Thesis=" + primary.thesis +
      " | Confirmation=" + primary.confirmation +
      " | Alternative=" + alt_label;

   out.execution_text =
      "Plan=" + primary.execution_plan +
      " | Invalidation=" + primary.invalidation;

   if(!primary.scenario_valid)
   {
      out.no_trade_reason =
         "Scenario rejected: insufficient dominance/coherence. " + primary.confirmation;
   }
   else if(ambiguity_high)
   {
      out.no_trade_reason =
         "Scenario conflict: primary and alternative remain too close. Await cleaner confirmation.";
   }
   else if(out.setup_state == SW_SETUP_STATE_MONITOR ||
            out.setup_state == SW_SETUP_STATE_FORMING ||
            out.setup_state == SW_SETUP_STATE_POTENTIAL)
   {
      out.no_trade_reason =
         "Scenario valid but not fully executable yet. " + primary.confirmation;
   }
   else
   {
      out.no_trade_reason = "";
   }
   }

   // --- State-based swing intelligence (initial hybrid layer) ---
   MarketObservation obs;
   ScenarioState scenario_state;
   PolicyDecision policy_state;
   ZeroMemory(obs);
   ZeroMemory(scenario_state);
   ZeroMemory(policy_state);

   if(structure_bullish)
      obs.structure_state = ST_BULLISH;
   else if(structure_bearish)
      obs.structure_state = ST_BEARISH;
   else
      obs.structure_state = ST_NEUTRAL;

   if(phase_is_continuation)
      obs.phase_state = PS_CONTINUATION;
   else if(phase_is_range)
      obs.phase_state = PS_ROTATION;
   else if(phase_is_stop_hunt_shift || phase_warns_reversal)
      obs.phase_state = PS_TRANSITION;
   else
      obs.phase_state = PS_UNKNOWN;

   if(liquidity_event_valid && liquidity_is_raid)
      obs.liquidity_state = LS_SWEEP;
   else if(liquidity_event_valid && liquidity_reclaim_confirmed)
      obs.liquidity_state = LS_RECLAIM;
   else if(liquidity_trap_risk_high || raid_without_delivery)
      obs.liquidity_state = LS_TRAP;
   else
      obs.liquidity_state = LS_NEUTRAL;

   if(orderflow_confirms_buy)
      obs.orderflow_state = OF_BUY_PRESSURE;
   else if(orderflow_confirms_sell)
      obs.orderflow_state = OF_SELL_PRESSURE;
   else if(orderflow_conflict)
      obs.orderflow_state = OF_MIXED;
   else if(orderflow_is_weak)
      obs.orderflow_state = OF_UNKNOWN;
   else
      obs.orderflow_state = OF_UNKNOWN;

   if(zone_supports_buy)
      obs.valuation_state = VS_DISCOUNT;
   else if(zone_supports_sell)
      obs.valuation_state = VS_PREMIUM;
   else if(valuation_unclear)
      obs.valuation_state = VS_UNKNOWN;
   else
      obs.valuation_state = VS_NEUTRAL;

   if(structure_clear && phase_is_continuation && !major_directional_conflict)
   {
      obs.regime_state = MRS_TREND;
      obs.regime_confidence = 72.0 + MathMin(20.0, structural_conf * 0.10);
   }
   else if(phase_is_range || rotational_environment)
   {
      obs.regime_state = MRS_RANGE;
      obs.regime_confidence = 68.0 + MathMin(15.0, out.ambiguity_score * 0.10);
   }
   else if(liquidity_event_valid && phase_is_stop_hunt_shift)
   {
      obs.regime_state = MRS_STOP_HUNT;
      obs.regime_confidence = 66.0 + MathMin(12.0, out.timing_confidence * 0.08);
   }
   else if(failed_bullish_continuation || failed_bearish_continuation || phase_warns_reversal)
   {
      obs.regime_state = MRS_REVERSAL;
      obs.regime_confidence = 60.0 + MathMin(12.0, out.execution_confidence * 0.08);
   }
   else
   {
      obs.regime_state = MRS_UNKNOWN;
      obs.regime_confidence = 40.0;
   }

   obs.structure_confidence = structural_conf;
   obs.phase_confidence      = out.timing_confidence;
   obs.liquidity_confidence  = out.liquidity_confidence;
   obs.orderflow_confidence  = out.execution_confidence;
   obs.valuation_confidence  = out.target_confidence;

   if(bullish_continuation)
   {
      scenario_state.scenario_id = SWS_BULLISH_CONTINUATION;
      scenario_state.direction = 1;
      scenario_state.confidence = 0.72 + MathMin(0.20, out.conviction / 200.0);
      scenario_state.valid = scenario_valid;
      scenario_state.lifecycle = (scenario_valid ? 3 : 2);
      scenario_state.dominance_score = out.conviction;
      scenario_state.thesis = "Continuation thesis remains dominant with supportive structure and delivery.";
      scenario_state.invalidation = "Fails if delivery weakens, zone breaks, or orderflow turns against the bias.";
   }
   else if(bearish_continuation)
   {
      scenario_state.scenario_id = SWS_BEARISH_CONTINUATION;
      scenario_state.direction = -1;
      scenario_state.confidence = 0.72 + MathMin(0.20, out.conviction / 200.0);
      scenario_state.valid = scenario_valid;
      scenario_state.lifecycle = (scenario_valid ? 3 : 2);
      scenario_state.dominance_score = out.conviction;
      scenario_state.thesis = "Continuation thesis remains dominant with supportive structure and delivery.";
      scenario_state.invalidation = "Fails if delivery weakens, zone breaks, or orderflow turns against the bias.";
   }
   else if(bullish_reversal_after_raid)
   {
      scenario_state.scenario_id = SWS_BULLISH_REVERSAL_AFTER_SWEEP;
      scenario_state.direction = 1;
      scenario_state.confidence = 0.68 + MathMin(0.16, out.conviction / 250.0);
      scenario_state.valid = scenario_valid;
      scenario_state.lifecycle = (scenario_valid ? 2 : 1);
      scenario_state.dominance_score = out.conviction;
      scenario_state.thesis = "Reversal after liquidity sweep is gaining traction.";
      scenario_state.invalidation = "Fails if sweep lacks delivery or price rejects the reaction zone.";
   }
   else if(bearish_reversal_after_raid)
   {
      scenario_state.scenario_id = SWS_BEARISH_REVERSAL_AFTER_SWEEP;
      scenario_state.direction = -1;
      scenario_state.confidence = 0.68 + MathMin(0.16, out.conviction / 250.0);
      scenario_state.valid = scenario_valid;
      scenario_state.lifecycle = (scenario_valid ? 2 : 1);
      scenario_state.dominance_score = out.conviction;
      scenario_state.thesis = "Reversal after liquidity sweep is gaining traction.";
      scenario_state.invalidation = "Fails if sweep lacks delivery or price rejects the reaction zone.";
   }
   else if(rotational_environment)
   {
      scenario_state.scenario_id = SWS_ROTATION;
      scenario_state.direction = 0;
      scenario_state.confidence = 0.55;
      scenario_state.valid = false;
      scenario_state.lifecycle = 1;
      scenario_state.dominance_score = out.conflict_score;
      scenario_state.thesis = "Market appears rotational and lacks a clean directional edge.";
      scenario_state.invalidation = "Directional thesis weakens if delivery and target alignment improve.";
   }
   else if(failed_bullish_continuation || failed_bearish_continuation)
   {
      scenario_state.scenario_id = SWS_FAILED_AUCTION;
      scenario_state.direction = (failed_bullish_continuation ? -1 : 1);
      scenario_state.confidence = 0.60;
      scenario_state.valid = false;
      scenario_state.lifecycle = 1;
      scenario_state.dominance_score = out.conflict_score;
      scenario_state.thesis = "Failed auction or weak continuation is the dominant read.";
      scenario_state.invalidation = "Fails if the failed move turns into a clean continuation.";
   }
   else
   {
      scenario_state.scenario_id = SWS_UNCLEAR;
      scenario_state.direction = 0;
      scenario_state.confidence = 0.45;
      scenario_state.valid = false;
      scenario_state.lifecycle = 0;
      scenario_state.dominance_score = out.conflict_score;
      scenario_state.thesis = "No clean scenario is yet dominant.";
      scenario_state.invalidation = "Directional validity improves if structure, liquidity, and orderflow align.";
   }

   if(no_trade || !scenario_valid || out.direction == 0)
   {
      policy_state.action = PA_WAIT;
      policy_state.confidence = 0.55;
      policy_state.reason = (scenario_state.scenario_id == SWS_UNCLEAR ? "unclear_state" : "no_trade_guard");
   }
   else if(executable_now && out.direction > 0)
   {
      policy_state.action = PA_ENTER_LONG;
      policy_state.confidence = 0.84;
      policy_state.reason = "state_ready_long";
   }
   else if(executable_now && out.direction < 0)
   {
      policy_state.action = PA_ENTER_SHORT;
      policy_state.confidence = 0.84;
      policy_state.reason = "state_ready_short";
   }
   else if(monitor_only)
   {
      policy_state.action = PA_MONITOR;
      policy_state.confidence = 0.70;
      policy_state.reason = "state_monitor";
   }
   else if(forming_only && out.direction > 0)
   {
      policy_state.action = PA_PREPARE_BUY;
      policy_state.confidence = 0.62;
      policy_state.reason = "state_forming_long";
   }
   else if(forming_only && out.direction < 0)
   {
      policy_state.action = PA_PREPARE_SELL;
      policy_state.confidence = 0.62;
      policy_state.reason = "state_forming_short";
   }
   else
   {
      policy_state.action = PA_WAIT;
      policy_state.confidence = 0.50;
      policy_state.reason = "state_wait";
   }

   if(!g_swing_state_machine.initialized)
      g_swing_state_machine.Init();
   if(!g_swing_experience_memory.initialized)
      g_swing_experience_memory.Init();

   string transition_reason = "";
   double transition_confidence = 0.0;
   g_swing_state_machine.current_state = TransitionSwingStateMachine(
      g_swing_state_machine.current_state,
      policy_state.action,
      scenario_state,
      obs,
      g_swing_experience_memory,
      transition_confidence,
      transition_reason);

   g_swing_state_machine.last_transition_count++;
   g_swing_state_machine.last_scenario_id = scenario_state.scenario_id;
   g_swing_state_machine.last_action = policy_state.action;
   g_swing_state_machine.current_confidence = policy_state.confidence;
   g_swing_state_machine.last_transition_score = transition_confidence;
   g_swing_state_machine.last_reason = transition_reason;

   ApplyMemoryAndNeuralBias(obs, scenario_state, policy_state, g_swing_experience_memory, g_swing_state_machine, policy_state);
   RecordSwingExperienceSnapshot(g_swing_experience_memory, obs, scenario_state, policy_state, out.entry_price, 0.0, 0.0);

   out.observation = obs;
   out.scenario = scenario_state;
   out.policy = policy_state;
   out.state_machine_state = g_swing_state_machine.current_state;
   out.state_machine_confidence = g_swing_state_machine.current_confidence;
   out.state_machine_reason = g_swing_state_machine.last_reason;

   out.learning_snapshot.regime_state = obs.regime_state;
   out.learning_snapshot.structure_state = obs.structure_state;
   out.learning_snapshot.phase_state = obs.phase_state;
   out.learning_snapshot.liquidity_state = obs.liquidity_state;
   out.learning_snapshot.orderflow_state = obs.orderflow_state;
   out.learning_snapshot.valuation_state = obs.valuation_state;
   out.learning_snapshot.scenario_id = scenario_state.scenario_id;
   out.learning_snapshot.action = policy_state.action;
   out.learning_snapshot.entry_price = out.entry_price;
   out.learning_snapshot.exit_price = 0.0;
   out.learning_snapshot.pnl = 0.0;
   out.learning_snapshot.risk_reward = out.rr_estimate;
   out.learning_snapshot.outcome_tag = (policy_state.action == PA_WAIT ? "pending" : "state_policy");

   return true;
} // <-- این بریس باید وجود داشته باشد

//======================================================================================
// ------------------------------------------------------------
// Scenario Hypothesis Layer (Non-Destructive)
// ------------------------------------------------------------
void CAIReadyStrategy::AnalyzeSICTScenarioHypothesis(
    SwingICTAnalysis &out,
    bool bullish_continuation,
    bool bearish_continuation,
    bool bullish_reversal_after_raid,
    bool bearish_reversal_after_raid,
    bool failed_bullish_continuation,
    bool failed_bearish_continuation,
    bool rotational_environment,
    bool unclear_delivery_environment,
    bool bullish_forming_bias,
    bool bearish_forming_bias,
    bool bullish_monitor_bias,
    bool bearish_monitor_bias)
   {
   // --------------------------------------------------
   // 1️⃣ Primary Scenario Resolution
   // --------------------------------------------------

   string primary_label = "none";
   int    primary_direction = 0;   // 1 = bullish, -1 = bearish, 0 = neutral
   double primary_score = 0.0;

   if(bullish_continuation)
   {
      primary_label     = "bullish_continuation";
      primary_direction = 1;
      primary_score     = 0.85;
   }
   else if(bearish_continuation)
   {
      primary_label     = "bearish_continuation";
      primary_direction = -1;
      primary_score     = 0.85;
   }
   else if(bullish_reversal_after_raid)
   {
      primary_label     = "bullish_reversal_after_raid";
      primary_direction = 1;
      primary_score     = 0.78;
   }
   else if(bearish_reversal_after_raid)
   {
      primary_label     = "bearish_reversal_after_raid";
      primary_direction = -1;
      primary_score     = 0.78;
   }
   else if(failed_bullish_continuation)
   {
      primary_label     = "failed_bullish_continuation";
      primary_direction = -1;
      primary_score     = 0.65;
   }
   else if(failed_bearish_continuation)
   {
      primary_label     = "failed_bearish_continuation";
      primary_direction = 1;
      primary_score     = 0.65;
   }
   else if(rotational_environment)
   {
      primary_label     = "rotational_environment";
      primary_direction = 0;
      primary_score     = 0.50;
   }
   else if(unclear_delivery_environment)
   {
      primary_label     = "unclear_delivery_environment";
      primary_direction = 0;
      primary_score     = 0.40;
   }

   // --------------------------------------------------
   // 2️⃣ Secondary Scenario (Forming / Monitor Bias)
   // --------------------------------------------------

   string secondary_label = "none";
   int    secondary_direction = 0;
   double secondary_score = 0.0;

   if(bullish_forming_bias)
   {
      secondary_label     = "bullish_forming_bias";
      secondary_direction = 1;
      secondary_score     = 0.55;
   }
   else if(bearish_forming_bias)
   {
      secondary_label     = "bearish_forming_bias";
      secondary_direction = -1;
      secondary_score     = 0.55;
   }
   else if(bullish_monitor_bias)
   {
      secondary_label     = "bullish_monitor_bias";
      secondary_direction = 1;
      secondary_score     = 0.45;
   }
   else if(bearish_monitor_bias)
   {
      secondary_label     = "bearish_monitor_bias";
      secondary_direction = -1;
      secondary_score     = 0.45;
   }

   // --------------------------------------------------
   // 3️⃣ Conflict & Ambiguity Estimation (Non-Destructive)
   // --------------------------------------------------

   double conflict_score = 0.0;

   if(primary_direction != 0 && secondary_direction != 0 &&
      primary_direction != secondary_direction)
   {
      conflict_score = 0.35;  // directional disagreement
   }

   if(rotational_environment)
      conflict_score += 0.15;

   if(unclear_delivery_environment)
      conflict_score += 0.20;

   if(conflict_score > 1.0)
      conflict_score = 1.0;

   // --------------------------------------------------
   // 4️⃣ Inject Hypothesis Into Output (NO lifecycle changes)
   // --------------------------------------------------

   out.scenario_primary_label     = primary_label;
   out.scenario_secondary_label   = secondary_label;

   out.scenario_primary_score     = primary_score;
   out.scenario_secondary_score   = secondary_score;

   out.scenario_conflict_score    = conflict_score;

   // Directional hypothesis (non-binding)
   if(primary_direction != 0)
      out.hypothesis_direction = primary_direction;
   else
      out.hypothesis_direction = secondary_direction;

   // Ambiguity overlay (does NOT replace original ambiguity logic)
   out.hypothesis_ambiguity_overlay =
      (1.0 - primary_score) + conflict_score;

}



//--------------------------------------------------------------------------------------
void CAIReadyStrategy::ProjectSwingToStrategyDecision(const SwingLanding &landing,
                                                      const SwingICTAnalysis &analysis,
                                                      StrategyDecision &d)
{
   d.swing_conviction      = analysis.conviction;
   d.state_regime          = analysis.observation.regime_state;
   d.state_structure       = analysis.observation.structure_state;
   d.state_phase           = analysis.observation.phase_state;
   d.state_liquidity       = analysis.observation.liquidity_state;
   d.state_orderflow       = analysis.observation.orderflow_state;
   d.state_valuation       = analysis.observation.valuation_state;
   d.state_scenario_id     = analysis.scenario.scenario_id;
   d.policy_action         = analysis.policy.action;
   d.policy_confidence     = analysis.policy.confidence;
   d.policy_reason         = analysis.policy.reason;
   d.state_observation     = analysis.observation;
   d.state_scenario        = analysis.scenario;
   d.state_policy          = analysis.policy;
   d.last_trade_experience = analysis.learning_snapshot;
   d.state_machine_state   = analysis.state_machine_state;
   d.state_machine_confidence = analysis.state_machine_confidence;
   d.state_machine_reason  = analysis.state_machine_reason;
   d.swing_entry_price     = analysis.entry_price;
   d.swing_sl_price        = analysis.sl_price;
   d.swing_tp1_price       = analysis.tp1_price;
   d.swing_tp2_price       = analysis.tp2_price;
   d.swing_tp3_price       = analysis.tp3_price;
   d.swing_rr_estimate     = analysis.rr_estimate;

   d.swing_setup_state     = analysis.setup_state;
   d.swing_setup_archetype = analysis.setup_archetype;
   d.swing_failure_mode    = analysis.failure_mode;
   d.swing_direction       = analysis.direction;
   d.swing_valid_setup     = analysis.valid_setup;

   // ------------------------------------------------------------
   // 1) Hard invalid states always collapse to HOLD
   // ------------------------------------------------------------
   if(analysis.setup_state == SW_SETUP_STATE_INVALID ||
      analysis.setup_state == SW_SETUP_STATE_MISSED ||
      analysis.setup_state == SW_SETUP_STATE_EXPIRED ||
      analysis.direction == 0)
   {
      d.decision = DECISION_HOLD;
      return;
   }

   // ------------------------------------------------------------
   // 2) Hard failure modes that should never pass into execution
   // ------------------------------------------------------------
   bool hard_failure = false;

   if(analysis.failure_mode == SW_FAILURE_INVALIDATION_WRONG_SIDE ||
      analysis.failure_mode == SW_FAILURE_WEAK_LIQUIDITY_EVENT ||
      analysis.failure_mode == SW_FAILURE_WEAK_ENTRY_TRIGGER ||
      analysis.failure_mode == SW_FAILURE_LATE_ENTRY)
   {
      hard_failure = true;
   }

#ifdef SW_FAILURE_TARGET_UNCLEAR
   if(analysis.failure_mode == SW_FAILURE_TARGET_UNCLEAR)
      hard_failure = true;
#endif

#ifdef SW_FAILURE_MISSING_CONTEXT
   if(analysis.failure_mode == SW_FAILURE_MISSING_CONTEXT)
      hard_failure = true;
#endif

#ifdef SW_FAILURE_INVALIDATION_TOO_WIDE
   if(analysis.failure_mode == SW_FAILURE_INVALIDATION_TOO_WIDE)
      hard_failure = true;
#endif

   if(hard_failure)
   {
      d.decision = DECISION_HOLD;
      return;
   }

   // ------------------------------------------------------------
   // 3) States that can participate in execution workflow
   // READY/TRIGGERED are executable by default.
   // FORMING can also execute if the setup is already mechanically complete.
   // ------------------------------------------------------------
   bool executable_state =
      (analysis.setup_state == SW_SETUP_STATE_READY ||
       analysis.setup_state == SW_SETUP_STATE_TRIGGERED);

   bool mechanically_tradeable =
      (analysis.valid_setup == 1 &&
       analysis.direction != 0 &&
       analysis.entry_price > 0.0 &&
       analysis.invalidation_reference_price > 0.0 &&
       analysis.sl_price > 0.0 &&
       analysis.tp1_price > 0.0 &&
       analysis.rr_estimate >= 1.5);

   bool forming_override =
      (analysis.setup_state == SW_SETUP_STATE_FORMING && mechanically_tradeable);

   bool potential_override =
      (analysis.setup_state == SW_SETUP_STATE_POTENTIAL && mechanically_tradeable);

#ifdef SW_SETUP_STATE_MONITOR
   bool monitor_override =
      (analysis.setup_state == SW_SETUP_STATE_MONITOR &&
       mechanically_tradeable &&
       analysis.rr_estimate >= 2.0);
#else
   bool monitor_override = false;
#endif

   bool tradable_state = (executable_state || forming_override || potential_override || monitor_override);

   if(!tradable_state)
   {
      d.decision = DECISION_HOLD;
      return;
   }

   // ------------------------------------------------------------
   // 4) Quality-only failures are allowed if setup is mechanically complete
   // ------------------------------------------------------------
   bool quality_failure_only = false;

   if(analysis.failure_mode == SW_FAILURE_NONE ||
      analysis.failure_mode == SW_FAILURE_WEAK_STRUCTURE ||
      analysis.failure_mode == SW_FAILURE_WEAK_ZONE_QUALITY ||
      analysis.failure_mode == SW_FAILURE_WEAK_ORDERFLOW)
   {
      quality_failure_only = true;
   }

#ifdef SW_FAILURE_WEAK_BIAS
   if(analysis.failure_mode == SW_FAILURE_WEAK_BIAS)
      quality_failure_only = true;
#endif

#ifdef SW_FAILURE_PD_MODEL_UNCLEAR
   if(analysis.failure_mode == SW_FAILURE_PD_MODEL_UNCLEAR)
      quality_failure_only = true;
#endif

   if(!analysis.valid_setup)
   {
      d.decision = DECISION_HOLD;
      return;
   }

   if(!mechanically_tradeable && !executable_state)
   {
      d.decision = DECISION_HOLD;
      return;
   }

   if(!(analysis.failure_mode == SW_FAILURE_NONE || quality_failure_only))
   {
      d.decision = DECISION_HOLD;
      return;
   }

   // ------------------------------------------------------------
   // 5) Final directional projection
   // ------------------------------------------------------------
   if(analysis.policy.action == PA_ENTER_LONG || analysis.policy.action == PA_PREPARE_BUY)
   {
      d.decision = DECISION_PREPARE_BUY;
   }
   else if(analysis.policy.action == PA_ENTER_SHORT || analysis.policy.action == PA_PREPARE_SELL)
   {
      d.decision = DECISION_PREPARE_SELL;
   }
   else if(analysis.direction > 0)
   {
      d.decision = DECISION_PREPARE_BUY;
   }
   else if(analysis.direction < 0)
   {
      d.decision = DECISION_PREPARE_SELL;
   }
   else
   {
      d.decision = DECISION_HOLD;
   }
}

void CAIReadyStrategy::FillSwingFallbackDecision(StrategyDecision &d)
{
   d.swing_entry_price     = 0.0;
   d.swing_sl_price        = 0.0;
   d.swing_tp1_price       = 0.0;
   d.swing_tp2_price       = 0.0;
   d.swing_tp3_price       = 0.0;
   d.swing_rr_estimate     = 0.0;

   d.swing_conviction      = 0.0;
   d.swing_setup_state     = SW_SETUP_STATE_INVALID;
   d.swing_setup_archetype = SW_ARCHETYPE_UNCLEAR;
   d.swing_failure_mode    = SW_FAILURE_NONE;
   d.swing_direction       = 0;
   d.swing_valid_setup     = false;

   d.state_regime          = MRS_UNKNOWN;
   d.state_structure       = ST_UNKNOWN;
   d.state_machine_state   = SW_SM_STATE_IDLE;
   d.state_machine_confidence = 0.0;
   d.state_machine_reason  = "fallback";
   d.state_phase           = PS_UNKNOWN;
   d.state_liquidity       = LS_UNKNOWN;
   d.state_orderflow       = OF_UNKNOWN;
   d.state_valuation       = VS_UNKNOWN;
   d.state_scenario_id     = SWS_NONE;
   d.policy_action         = PA_WAIT;
   d.policy_confidence     = 0.0;
   d.policy_reason         = "fallback";

   d.decision              = DECISION_HOLD;
}


void CAIReadyStrategy::FillNotebookAndRegime(const FeaturesPayload &f,
                                             const SwingICTAnalysis &analysis,
                                             StrategyDecision &d)
{
   d.ai_notebook.retail_emotional_index =
      (f.lance_buying_exhaustion_pct + f.lance_selling_exhaustion_pct) / 2.0;

   if(f.lance_sr_test_count > 3)
      d.ai_notebook.retail_emotional_index += 15.0;

   d.ai_notebook.retail_emotional_index =
      MathMax(0.0, MathMin(100.0, d.ai_notebook.retail_emotional_index));

   d.ai_notebook.institutional_activity = f.ict_ob_volume_ratio;

   if(f.ict_silver_bullet_vol > 0)
      d.ai_notebook.institutional_activity += 1.5;

   if(f.ict_turtle_soup_vol > 0)
      d.ai_notebook.institutional_activity += 1.0;

   d.ai_notebook.institutional_activity =
      MathMax(0.0, MathMin(100.0, d.ai_notebook.institutional_activity));

   // Prefer swing analysis regime if present; otherwise keep legacy fallback.
   if(analysis.setup_archetype == SW_ARCHETYPE_ROTATION_FADE)
      d.ai_notebook.market_regime = 2;
   else if(analysis.direction != 0 &&
           (analysis.setup_state == SW_SETUP_STATE_READY ||
            analysis.setup_state == SW_SETUP_STATE_MONITOR ||
            analysis.setup_state == SW_SETUP_STATE_FORMING
#ifdef SW_SETUP_STATE_TRIGGERED
            || analysis.setup_state == SW_SETUP_STATE_TRIGGERED
#endif
            ))
      d.ai_notebook.market_regime = 1;
   else if(f.ict_choch_score >= 100.0 || f.ict_bos_strength >= 100.0)
      d.ai_notebook.market_regime = 1;
   else if(f.ict_turtle_soup_vol > 0 || f.lance_h1_stop_hunt_fbo)
      d.ai_notebook.market_regime = 2;
   else
      d.ai_notebook.market_regime = 0;

   ArrayInitialize(d.ai_notebook.notebook_summary, 0);

   string summary = "";

   // Primary summary from stateful V4.2 fields, not fragile text matching.
   if(analysis.valid_setup)
   {
      if(analysis.setup_archetype == SW_ARCHETYPE_CONTINUATION_PULLBACK)
      {
         summary = (analysis.direction > 0)
            ? "bull_cont_pullback_ready"
            : "bear_cont_pullback_ready";
      }
      else if(analysis.setup_archetype == SW_ARCHETYPE_CONTINUATION_RECLAIM)
      {
         summary = (analysis.direction > 0)
            ? "bull_cont_reclaim_ready"
            : "bear_cont_reclaim_ready";
      }
      else if(analysis.setup_archetype == SW_ARCHETYPE_REVERSAL_AFTER_SWEEP)
      {
         summary = (analysis.direction > 0)
            ? "bull_rev_sweep_ready"
            : "bear_rev_sweep_ready";
      }
      else if(analysis.setup_archetype == SW_ARCHETYPE_REVERSAL_AFTER_DISPLACEMENT)
      {
         summary = (analysis.direction > 0)
            ? "bull_rev_displacement_ready"
            : "bear_rev_displacement_ready";
      }
#ifdef SW_ARCHETYPE_FAILED_AUCTION_FADE
      else if(analysis.setup_archetype == SW_ARCHETYPE_FAILED_AUCTION_FADE)
      {
         summary = (analysis.direction > 0)
            ? "bull_failed_auction_ready"
            : "bear_failed_auction_ready";
      }
#endif
      else if(StringLen(analysis.archetype_label) > 0)
      {
         summary = analysis.archetype_label + "_ready";
      }
      else if(StringLen(analysis.scenario_label) > 0)
      {
         summary = analysis.scenario_label + "_ready";
      }
   }
   else
   {
      if(analysis.setup_state == SW_SETUP_STATE_MONITOR)
      {
         summary = (analysis.direction > 0)
            ? "bull_monitor"
            : (analysis.direction < 0 ? "bear_monitor" : "monitor");
      }
      else if(analysis.setup_state == SW_SETUP_STATE_FORMING)
      {
         summary = (analysis.direction > 0)
            ? "bull_forming"
            : (analysis.direction < 0 ? "bear_forming" : "forming");
      }
      else if(analysis.setup_state == SW_SETUP_STATE_POTENTIAL)
      {
         summary = (analysis.direction > 0)
            ? "bull_potential"
            : (analysis.direction < 0 ? "bear_potential" : "potential");
      }
#ifdef SW_SETUP_STATE_TRIGGERED
      else if(analysis.setup_state == SW_SETUP_STATE_TRIGGERED)
      {
         summary = (analysis.direction > 0)
            ? "bull_triggered"
            : (analysis.direction < 0 ? "bear_triggered" : "triggered");
      }
#endif
      else if(analysis.setup_state == SW_SETUP_STATE_MISSED)
      {
         summary = (analysis.direction > 0)
            ? "bull_missed"
            : (analysis.direction < 0 ? "bear_missed" : "missed");
      }
      else if(analysis.failure_mode == SW_FAILURE_DIRECTION_CONFLICT)
      {
         summary = "direction_conflict";
      }
      else if(analysis.failure_mode == SW_FAILURE_WEAK_STRUCTURE)
      {
         summary = "weak_structure";
      }
      else if(analysis.failure_mode == SW_FAILURE_WEAK_LIQUIDITY_EVENT)
      {
         summary = "weak_liquidity_event";
      }
      else if(analysis.failure_mode == SW_FAILURE_WEAK_ZONE_QUALITY)
      {
         summary = "weak_zone_quality";
      }
      else if(analysis.failure_mode == SW_FAILURE_WEAK_ORDERFLOW)
      {
         summary = "weak_orderflow";
      }
      else if(analysis.failure_mode == SW_FAILURE_WEAK_ENTRY_TRIGGER)
      {
         summary = "invalid_entry";
      }
      else if(analysis.failure_mode == SW_FAILURE_LATE_ENTRY)
      {
         summary = "late_entry";
      }
#ifdef SW_FAILURE_INVALIDATION_TOO_WIDE
      else if(analysis.failure_mode == SW_FAILURE_INVALIDATION_TOO_WIDE)
      {
         summary = "invalidation_too_wide";
      }
#endif
      else if(analysis.setup_archetype == SW_ARCHETYPE_ROTATION_FADE)
      {
         summary = "range_rotation_no_trade";
      }
      else if(StringLen(analysis.failure_label) > 0)
      {
         summary = analysis.failure_label;
      }
      else if(StringLen(analysis.scenario_label) > 0)
      {
         summary = analysis.scenario_label + "_blocked";
      }
   }

   // Secondary fallback to scenario/archetype labels.
   if(StringLen(summary) == 0 && StringLen(analysis.archetype_label) > 0)
      summary = analysis.archetype_label;

   if(StringLen(summary) == 0 && StringLen(analysis.scenario_label) > 0)
      summary = analysis.scenario_label;

   // Final fallback to human narrative.
   if(StringLen(summary) == 0 && StringLen(analysis.no_trade_reason) > 0)
      summary = analysis.no_trade_reason;
   if(StringLen(summary) == 0 && StringLen(analysis.narrative_text) > 0)
      summary = analysis.narrative_text;
   if(StringLen(summary) == 0)
      summary = "no_clear_scenario";

   StringToCharArray(summary,
                     d.ai_notebook.notebook_summary,
                     0,
                     ArraySize(d.ai_notebook.notebook_summary) - 1);
}
//----------------------------------------------
string CAIReadyStrategy::SwingSetupStateToString(const int state)
{
   switch(state)
   {
      case SW_SETUP_STATE_INVALID:   return "invalid";
      case SW_SETUP_STATE_POTENTIAL: return "potential";
      case SW_SETUP_STATE_FORMING:   return "forming";
      case SW_SETUP_STATE_MONITOR:   return "monitor";
      case SW_SETUP_STATE_READY:     return "ready";
      case SW_SETUP_STATE_TRIGGERED: return "triggered";
      case SW_SETUP_STATE_MISSED:    return "missed";
      case SW_SETUP_STATE_EXPIRED:   return "expired";
   }
   return "unknown";
}

string CAIReadyStrategy::SwingArchetypeToString(const int archetype)
{
   switch(archetype)
   {
      case SW_ARCHETYPE_NONE:                          return "none";
      case SW_ARCHETYPE_CONTINUATION_PULLBACK:         return "continuation_pullback";
      case SW_ARCHETYPE_CONTINUATION_IMBALANCE_RETEST: return "continuation_imbalance_retest";
      case SW_ARCHETYPE_CONTINUATION_RECLAIM:          return "continuation_reclaim";
      case SW_ARCHETYPE_REVERSAL_AFTER_SWEEP:          return "reversal_after_sweep";
      case SW_ARCHETYPE_REVERSAL_AFTER_DISPLACEMENT:   return "reversal_after_displacement";
      case SW_ARCHETYPE_ROTATION_FADE:                 return "rotation_fade";
      case SW_ARCHETYPE_FAILED_AUCTION_FADE:           return "failed_auction_fade";
      case SW_ARCHETYPE_UNCLEAR:                       return "unclear";
   }
   return "unknown";
}

string CAIReadyStrategy::SwingFailureModeToString(const int failure_mode)
{
   switch(failure_mode)
   {
      case SW_FAILURE_NONE:                   return "none";
      case SW_FAILURE_DIRECTION_CONFLICT:     return "direction_conflict";
      case SW_FAILURE_WEAK_STRUCTURE:         return "weak_structure";
      case SW_FAILURE_WEAK_LIQUIDITY_EVENT:   return "weak_liquidity_event";
      case SW_FAILURE_WEAK_ZONE_QUALITY:      return "weak_zone_quality";
      case SW_FAILURE_WEAK_ORDERFLOW:         return "weak_orderflow";
      case SW_FAILURE_WEAK_ENTRY_TRIGGER:     return "weak_entry_trigger";
      case SW_FAILURE_TARGET_TOO_CLOSE:       return "target_too_close";
      case SW_FAILURE_INVALIDATION_TOO_WIDE:  return "invalidation_too_wide";
      case SW_FAILURE_SESSION_HOSTILE:        return "session_hostile";
      case SW_FAILURE_LATE_ENTRY:             return "late_entry";
      case SW_FAILURE_POST_SWEEP_EXHAUSTION:  return "post_sweep_exhaustion";
      case SW_FAILURE_AMBIGUOUS_ENVIRONMENT:  return "ambiguous_environment";
      case SW_FAILURE_INVALIDATION_WRONG_SIDE:  return "invalidation_wrong_side";

   }
   return "unknown";
}

string CAIReadyStrategy::DumpSwingICTAnalysis(const SwingICTAnalysis &a)
{
   string s = "";

   s += "SwingICTAnalysis";
   s += " | dir=" + IntegerToString(a.direction);
   s += " | valid=" + IntegerToString((int)a.valid_setup);
   s += " | state=" + SwingSetupStateToString(a.setup_state);
   s += " | archetype=" + SwingArchetypeToString(a.setup_archetype);
   s += " | failure=" + SwingFailureModeToString(a.failure_mode);

   s += " | conviction=" + DoubleToString(a.conviction, 2);
   s += " | risk=" + DoubleToString(a.risk, 2);
   s += " | readiness=" + DoubleToString(a.readiness, 2);

   s += " | structural=" + DoubleToString(a.structural_score, 2);
   s += " | liquidity=" + DoubleToString(a.liquidity_score, 2);
   s += " | orderflow=" + DoubleToString(a.orderflow_score, 2);
   s += " | entry=" + DoubleToString(a.entry_score, 2);
   s += " | tactical=" + DoubleToString(a.tactical_score, 2);

   s += " | entry_price=" + DoubleToString(a.entry_price, _Digits);
   s += " | sl=" + DoubleToString(a.sl_price, _Digits);
   s += " | tp1=" + DoubleToString(a.tp1_price, _Digits);
   s += " | tp2=" + DoubleToString(a.tp2_price, _Digits);
   s += " | tp3=" + DoubleToString(a.tp3_price, _Digits);
   s += " | rr=" + DoubleToString(a.rr_estimate, 2);

   s += " | struct_conf=" + DoubleToString(a.structural_confidence, 2);
   s += " | liq_conf=" + DoubleToString(a.liquidity_confidence, 2);
   s += " | exec_conf=" + DoubleToString(a.execution_confidence, 2);
   s += " | timing_conf=" + DoubleToString(a.timing_confidence, 2);
   s += " | target_conf=" + DoubleToString(a.target_confidence, 2);

   s += " | ctx_align=" + DoubleToString(a.context_alignment_score, 2);
   s += " | delivery=" + DoubleToString(a.delivery_quality_score, 2);
   s += " | timing_q=" + DoubleToString(a.timing_quality_score, 2);
   s += " | target_q=" + DoubleToString(a.target_quality_score, 2);
   s += " | path_clean=" + DoubleToString(a.expected_path_cleanliness, 2);
   s += " | narrative_stability=" + DoubleToString(a.narrative_stability_score, 2);
   s += " | ambiguity=" + DoubleToString(a.ambiguity_score, 2);

   s += " | scenario_label=" + a.scenario_label;
   s += " | archetype_label=" + a.archetype_label;
   s += " | failure_label=" + a.failure_label;
   s += " | no_trade_reason=" + a.no_trade_reason;

   return s;
}

//----------------------------------------------
void CAIReadyStrategy::out_features_to_ai(const FeaturesPayload &f,
                                          StrategyDecision &d)
{
   if(!GEN_Enable_Legacy_Fallback)
      return;

   d.symbol = f.symbol;

   SwingLanding     landing;
   SwingICTAnalysis analysis;

   ZeroMemory(landing);
   ZeroMemory(analysis);

   FillSwingFallbackDecision(d);

   bool ok_landing = BuildSwingLanding(f, landing);
   bool ok_ict = false;

   if(ok_landing)
   {
      ok_ict = RunSwingICTAnalysis(landing, analysis);
     // Print(DumpSwingICTAnalysis(analysis));
   }
   else
   {
   //  Print("SwingLanding build failed for symbol=", f.symbol);
   }

   if(ok_landing && ok_ict)
      ProjectSwingToStrategyDecision(landing, analysis, d);

   FillNotebookAndRegime(f, analysis, d);

   Print("StrategyDecision"
         + string(" | symbol=") + d.symbol
         + " | decision=" + IntegerToString((int)d.decision)
         + " | swing_conviction=" + DoubleToString(d.swing_conviction, 2)
         + " | entry=" + DoubleToString(d.swing_entry_price, _Digits)
         + " | sl=" + DoubleToString(d.swing_sl_price, _Digits)
         + " | tp1=" + DoubleToString(d.swing_tp1_price, _Digits)
         + " | tp2=" + DoubleToString(d.swing_tp2_price, _Digits)
         + " | tp3=" + DoubleToString(d.swing_tp3_price, _Digits)
         + " | rr=" + DoubleToString(d.swing_rr_estimate, 2)
         + " | setup_state=" + IntegerToString(d.swing_setup_state)
         + " | archetype=" + IntegerToString(d.swing_setup_archetype)
         + " | failure=" + IntegerToString(d.swing_failure_mode));
   }

//-------------------------------------




//+------------------------------------------------------------------+
//| ATR helper                                                       |
//+------------------------------------------------------------------+
double GetATR(const string symbol, ENUM_TIMEFRAMES tf, int period)
  {
   int handle = iATR(symbol, tf, period);
   if(handle == INVALID_HANDLE)
      return 0.0;

   double buf[];
   double result = 0.0;

   if(CopyBuffer(handle, 0, 0, 1, buf) > 0)
      result = buf[0];

   IndicatorRelease(handle);

   return result;
  }


//====================================================================
// CBrain - main orchestrator
//====================================================================
class CBrain
  {
private:
   string               m_watchlist[];
   datetime             m_symbol_last_processed[];
   CBaseStrategyEngine* m_strategy_core;
   TradeSetup           m_setup_pool[];
   ulong                m_id_counter;

   void                 FetchAndCache(string symbol, SymbolPackage &out_package);
   void                 TapUnit1(const SymbolPackage &raw);
   void                 TapUnit3(const TradeSetup &setup);
   
   void                 ExtractFeatures(const SymbolPackage &raw,
                                        FeaturesPayload &out_features);
   void                 TapUnit2(const FeaturesPayload &features);
   void                 TapUnit4(const TradeSetup &setup);
   void                 TapUnit6(const string symbol, const Bucket6Entry &entry);
  
   void                 ProcessSetupGeneration(const StrategyDecision &decision,
                                               const SymbolPackage &raw);
   void                 MonitorAndEnforceRules(const FeaturesPayload &features);
   void                 LogSetupToCSV(const TradeSetup &setup);
   bool                 IsSetupStillValidForEntry(const TradeSetup &setup,
                                                  const FeaturesPayload &features);

   double               SmartCryptoLot(const string symbol,
                                       double conviction);
   double               NormalizeToRange(double value,
                                         double min_src, double max_src,
                                         double min_dst, double max_dst);

   double               ComputeSmartSwingSL(const SymbolPackage &raw,
                                            double entry_price,
                                            bool   is_buy);
   double               ResolveUnit4SwingSL(const SymbolPackage &raw,
                                           double entry_price,
                                           bool   is_buy);
   double               ResolveUnit4ScalpSL(const StrategyDecision &decision,
                                           const SymbolPackage &raw,
                                           double entry_price,
                                           bool   is_buy);
  int  FindSetupIndexById(ulong id) const;
  void ApplyExecutionReportToSetup(TradeSetup &setup, const TradeExecutionReport &report);
                                          
                                            
public:
                        CBrain(void);
                       ~CBrain(void);

   bool                 InitializeBrain(const string &watchlist[],
                                        CBaseStrategyEngine *engine_ptr);
   void                 ProcessNextTick(void);

   int                  FetchPendingSetups(TradeSetup &out_list[]);
   void                 SyncSetupState(ulong id, ENUM_SETUP_STATE new_state);
   
   
   void SyncSetupReport(const TradeExecutionReport &report);
  };
//---------------------------------------------------------------------
void CBrain::TapUnit1(const SymbolPackage &raw)
{
   BRLM_TapUnit1(raw.symbol_name,
                 raw.total_candles_per_tf,
                 (raw.tf_available[0] > 0),
                 (raw.tf_available[1] > 0),
                 (raw.tf_available[2] > 0),
                 (raw.tf_available[3] > 0),
                 (raw.tf_available[4] > 0),
                 (raw.tf_available[5] > 0),
                 (raw.tf_available[6] > 0),
                 (raw.tf_available[7] > 0));
}

void CBrain::TapUnit2(const FeaturesPayload &features)
{
   BRLM_TapUnit2(features);
}

void CBrain::TapUnit3(const TradeSetup &setup)
{
   BRLM_TapUnit3(setup);
}

void CBrain::TapUnit4(const TradeSetup &setup)
{
   BRLM_TapUnit4(setup);
}

void CBrain::TapUnit6(const string symbol, const Bucket6Entry &entry)
{
   BRLM_TapUnit6(symbol, entry);
}
//+------------------------------------------------------------------+
//| Smart Stop Loss                                                  |
//+------------------------------------------------------------------+
double CBrain::NormalizeToRange(double value,
                                double min_src, double max_src,
                                double min_dst, double max_dst)
  {
   if(max_src - min_src <= 0.0)
      return (min_dst + max_dst) * 0.5;

   double x = (value - min_src) / (max_src - min_src);
   if(x < 0.0) x = 0.0;
   if(x > 1.0) x = 1.0;

   return min_dst + x * (max_dst - min_dst);
  }

//+------------------------------------------------------------------+
//| تابع کمکی برای محدود کردن مقادیر                                 |
//+------------------------------------------------------------------+
double ClampDouble(double value, double min_val, double max_val)
  {
   if(value < min_val) return min_val;
   if(value > max_val) return max_val;
   return value;
  }

//+------------------------------------------------------------------+
//| محاسبه حد ضرر هوشمند سوئینگ (عضو کلاس)                          |
//+------------------------------------------------------------------+
double CBrain::ComputeSmartSwingSL(const SymbolPackage &raw,
                                   double              entry_price,
                                   bool                is_buy)
  {
   double point = SymbolInfoDouble(raw.symbol_name, SYMBOL_POINT);
   if(point <= 0.0)
      point = 0.0001;

   int digits = (int)SymbolInfoInteger(raw.symbol_name, SYMBOL_DIGITS);

   double pip_size = point;
   if(digits == 3 || digits == 5)
      pip_size = 10.0 * point;

   FeaturesPayload feat;
   ExtractFeatures(raw, feat);

   if(feat.symbol == "")
     {
      double fallback_distance = 40.0 * point;
      double min_sl_distance   = 30.0 * pip_size;

      if(fallback_distance < min_sl_distance)
         fallback_distance = min_sl_distance;

      double fallback_sl = is_buy ? (entry_price - fallback_distance)
                                  : (entry_price + fallback_distance);

      return NormalizeDouble(fallback_sl, digits);
     }

   double poi_prox   = ClampDouble(feat.ict_htf_poi_proximity,        0.0, 500.0);
   double liq_dist   = ClampDouble(feat.ict_liquidity_pool_distance,  0.0, 500.0);
   double brk_dist   = ClampDouble(feat.ict_breaker_zone_dist,        0.0, 300.0);
   double mit_pct    = ClampDouble(feat.ict_mitigation_pct,           0.0, 100.0);
   double rej_shadow = ClampDouble(feat.ict_rejection_block_shadow,  -100.0, 100.0);

   double bos       = ClampDouble(feat.ict_bos_strength,                   0.0, 100.0);
   double choch     = ClampDouble(feat.ict_choch_score,                    0.0, 100.0);
   double disp      = ClampDouble(feat.ict_displacement_strength,          0.0, 3.0);
   double msb_micro = ClampDouble(feat.ict_micro_structure_break_strength, 0.0, 3.0);

   double n_poi   = ClampDouble(poi_prox / 500.0, 0.0, 1.0);
   double n_liq   = ClampDouble(liq_dist / 500.0, 0.0, 1.0);
   double n_brk   = ClampDouble(brk_dist / 300.0, 0.0, 1.0);
   double n_mit   = ClampDouble(mit_pct / 100.0, 0.0, 1.0);
   double n_rej   = ClampDouble((rej_shadow >= 0.0 ? rej_shadow / 100.0 : -rej_shadow / 100.0), 0.0, 1.0);
   double n_bos   = ClampDouble(bos / 100.0, 0.0, 1.0);
   double n_choch = ClampDouble(choch / 100.0, 0.0, 1.0);
   double n_disp  = ClampDouble(disp / 3.0, 0.0, 1.0);
   double n_msb   = ClampDouble(msb_micro / 3.0, 0.0, 1.0);

   double structural_depth =
      0.30 * n_liq +
      0.20 * n_poi +
      0.10 * n_brk +
      0.10 * n_mit +
      0.10 * n_rej +
      0.10 * n_bos +
      0.05 * n_choch +
      0.03 * n_disp +
      0.02 * n_msb;

   structural_depth = ClampDouble(structural_depth, 0.05, 1.0);

   double tci = ClampDouble(feat.regime_tci / 100.0, 0.0, 1.0);
   double rbp = ClampDouble(feat.regime_rbp / 100.0, 0.0, 1.0);
   double mrs = ClampDouble(feat.regime_mrs / 100.0, 0.0, 1.0);
   double scai = ClampDouble(feat.regime_scai / 100.0, 0.0, 1.0);
   double rav  = ClampDouble(feat.regime_rav / 100.0, 0.0, 1.0);

   double regime_trend_component =
      0.60 * tci +
      0.10 * (1.0 - rbp) +
      0.10 * (1.0 - mrs);

   double regime_shock_component =
      0.40 * scai +
      0.30 * rav +
      0.30 * rbp;

   regime_trend_component = ClampDouble(regime_trend_component, 0.0, 1.0);
   regime_shock_component = ClampDouble(regime_shock_component, 0.0, 1.0);

   double regime_factor = 1.0 + 0.7 * regime_shock_component - 0.4 * regime_trend_component;
   regime_factor = ClampDouble(regime_factor, 0.7, 1.7);

   double base_range_points = 80.0 * structural_depth;
   double zone_size = base_range_points * regime_factor * point;

   double min_zone = 15.0 * point;
   double max_zone = 80.0 * point;

   if(zone_size < min_zone) zone_size = min_zone;
   if(zone_size > max_zone) zone_size = max_zone;

   double zone_low, zone_high;
   if(is_buy)
     {
      zone_low  = entry_price - zone_size;
      zone_high = entry_price;
     }
   else
     {
      zone_low  = entry_price;
      zone_high = entry_price + zone_size;
     }

   double micro_risk =
      0.30 * ClampDouble(feat.ict_liquidity_sweep_reclaim_score / 100.0, 0.0, 1.0) +
      0.30 * ClampDouble(feat.scalp_orderflow_delta_spike / 100.0,       0.0, 1.0) +
      0.25 * ClampDouble(feat.lance_volume_climax_ratio / 100.0,         0.0, 1.0) +
      0.15 * ClampDouble(feat.scalp_micro_liquidity_void / 100.0,        0.0, 1.0);

   micro_risk = ClampDouble(micro_risk, 0.0, 1.0);

   double t = 0.4 + 0.6 * (1.0 - micro_risk);

   double sl_price;
   if(is_buy)
      sl_price = zone_low + (zone_high - zone_low) * t;
   else
      sl_price = zone_high - (zone_high - zone_low) * t;

   double min_dist = 20.0 * pip_size;
   if(is_buy && sl_price > entry_price - min_dist)
      sl_price = entry_price - min_dist;
   if(!is_buy && sl_price < entry_price + min_dist)
      sl_price = entry_price + min_dist;

   return NormalizeDouble(sl_price, digits);
  }

//+------------------------------------------------------------------+
//| مرجع Swing برای محاسبه Stop Loss در Unit 4                      |
//+------------------------------------------------------------------+
double CBrain::ResolveUnit4SwingSL(const SymbolPackage &raw,
                                    double              entry_price,
                                    bool                is_buy)
  {
   if(entry_price <= 0.0)
      return 0.0;

   return ComputeSmartSwingSL(raw, entry_price, is_buy);
  }

//+------------------------------------------------------------------+
//| مرجع Scalp برای محاسبه Stop Loss در Unit 4                      |
//+------------------------------------------------------------------+
double CBrain::ResolveUnit4ScalpSL(const StrategyDecision &decision,
                                    const SymbolPackage &raw,
                                    double entry_price,
                                    bool is_buy)
  {
   if(entry_price <= 0.0)
      return 0.0;

   double point = SymbolInfoDouble(raw.symbol_name, SYMBOL_POINT);
   if(point <= 0.0)
      point = 0.0001;

   int digits = (int)SymbolInfoInteger(raw.symbol_name, SYMBOL_DIGITS);
   double pip_size = (digits == 3 || digits == 5) ? 10.0 * point : point;

   double distance_pips = GetUnit3ExecutionDistancePips(decision, 1);
   double distance = distance_pips * pip_size;

   double fallback_sl = is_buy ? (entry_price - distance) : (entry_price + distance);
   return NormalizeDouble(fallback_sl, digits);
  }

//+------------------------------------------------------------------+
//| Constructor / Destructor                                         |
//+------------------------------------------------------------------+
CBrain::CBrain(void)
  {
   m_id_counter   = (ulong)TimeCurrent();
   m_strategy_core = NULL;
   ArrayResize(m_setup_pool, 0);
  }

CBrain::~CBrain(void)
  {
   if(m_strategy_core != NULL)
     {
      if(CheckPointer(m_strategy_core) == POINTER_DYNAMIC)
         delete m_strategy_core;
      m_strategy_core = NULL;
     }
  }

//+------------------------------------------------------------------+
//| Initialize                                                       |
//+------------------------------------------------------------------+
bool CBrain::InitializeBrain(const string &watchlist[],
                             CBaseStrategyEngine *engine_ptr)
  {
   if(ArraySize(watchlist) == 0 || engine_ptr == NULL)
      return false;

   int size = ArraySize(watchlist);
   ArrayResize(m_watchlist, size);
   ArrayResize(m_symbol_last_processed, size);
   ArrayInitialize(m_symbol_last_processed, 0);
   for(int i=0; i<size; i++)
      m_watchlist[i] = watchlist[i];

   m_strategy_core = engine_ptr;
   return true;
  }

//+------------------------------------------------------------------+
//|                               UNIT1
//             واحد ۱: دریافت اطلاعات مستقل از چارت با کش per-TF و snapshot کامل  |
//+------------------------------------------------------------------+
void CBrain::FetchAndCache(string symbol, SymbolPackage &out_package)
{
   out_package.symbol_name = symbol;
   out_package.total_candles_per_tf = 0;
   ArrayInitialize(out_package.tf_available, 0);

   ENUM_TIMEFRAMES tfs[8] =
      {PERIOD_M1, PERIOD_M5, PERIOD_M15, PERIOD_M30,
       PERIOD_H1, PERIOD_H4, PERIOD_D1, PERIOD_W1};

   if(!SymbolInfoInteger(symbol, SYMBOL_EXIST))
      return;

   // 🔥 آکولاد صحیح — فقط همین لازم بود
   if(!SymbolSelect(symbol, true))
   {
      // نماد انتخاب نشد، اما ادامه می‌دهیم
   }

   // 🔥 حلقه باید بیرون if باشد
   for(int i = 0; i < 8; i++)
   {
      out_package.tf_available[i] = 0;

      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      ResetLastError();

      int copied = CopyRates(symbol, tfs[i], 0, UNIT1_MAX_BARS, rates);

      if(copied >= UNIT1_MIN_BARS)
      {
         int fill_limit = MathMin(copied, UNIT1_MAX_BARS);

         if(Unit1_CopyRatesToTf(out_package, i, rates, fill_limit))
         {
            out_package.tf_available[i] = fill_limit;
            Unit1_WriteTfCache(symbol, i, out_package, fill_limit);
         }
         continue;
      }

      int cached_count = 0;
      if(Unit1_ReadTfCache(symbol, i, out_package, cached_count))
      {
         out_package.tf_available[i] = cached_count;
         continue;
      }

      Unit1_ClearTfBuffer(out_package, i);
   }

   int min_bars = UNIT1_MAX_BARS;
   bool has_any_tf = false;

   for(int i = 0; i < 8; i++)
   {
      if(out_package.tf_available[i] < UNIT1_MIN_BARS)
         continue;

      has_any_tf = true;
      if(out_package.tf_available[i] < min_bars)
         min_bars = out_package.tf_available[i];
   }

   out_package.total_candles_per_tf = has_any_tf ? min_bars : 0;

   bool all_tfs_ready = has_any_tf;
   for(int i = 0; i < 8; i++)
   {
      if(out_package.tf_available[i] < UNIT1_MIN_BARS)
      {
         all_tfs_ready = false;
         break;
      }
   }

   if(all_tfs_ready)
      Unit1_WriteFullSnapshot(symbol, out_package);
      
}

//+------------------------------------------------------------------+
//|                              UNIT2
//                          (یچر مچ شده ریاضی با ماتریس وزن‌دهی)    |
//+------------------------------------------------------------------+
void CBrain::ExtractFeatures(const SymbolPackage &raw, FeaturesPayload &out_features)
  {
   out_features.symbol = raw.symbol_name;

   // -----------------------------
   // مقداردهی اولیه قیمت‌های زون (برای جلوگیری از garbage)
   // -----------------------------
   out_features.price_current          = 0.0;
   out_features.price_ob               = 0.0;
   out_features.price_fvg_mid          = 0.0;
   out_features.price_liq_level        = 0.0;
   out_features.price_session_high     = 0.0;
   out_features.price_session_low      = 0.0;
   out_features.price_daily_high       = 0.0;
   out_features.price_daily_low        = 0.0;
   out_features.price_weekly_high      = 0.0;
   out_features.price_weekly_low       = 0.0;
   out_features.price_breaker_block_high = 0.0;
   out_features.price_breaker_block_low  = 0.0;
//-------------------------------------------------------------------------------
   out_features.pullback_completion_percent = 0.0;
   out_features.pullback_zone_alignment_score = 0.0;
   out_features.pullback_rejection_strength_percent = 0.0;
   out_features.pullback_extreme_depth_risk_percent = 0.0;
   out_features.pullback_structure_cleanliness_score = 0.0;
   out_features.pullback_time_decay_score = 0.0;
   out_features.pullback_target_hit_score = 0.0;
   out_features.pullback_post_touch_displacement_score = 0.0;
   out_features.pullback_invalidity_proximity_percent = 0.0;
   out_features.pullback_internal_chop_score = 0.0;

//------------------------------------------------------------------------------ 
   double point    = SymbolInfoDouble(raw.symbol_name, SYMBOL_POINT);
   int    digits   = (int)SymbolInfoInteger(raw.symbol_name, SYMBOL_DIGITS);
   double pip_size = (digits == 3 || digits == 5) ? 10.0 * point : point;
   // expose scale and HTF POI exact price to features payload
   out_features.point = point;
   out_features.digits = digits;
   out_features.pip_size = pip_size;
   // ===============================
   //  ۱. ICT FVG Size
   // ===============================
 
   double h3 = raw.m15[3].high;
   double l1 = raw.m15[1].low;
   out_features.ict_fvg_gap_size =
      (l1 > h3) ? (l1 - h3) / pip_size :
      ((h3 > l1) ? (h3 - l1) / pip_size : 0.0);

   // ۲. OrderBlock Volume Ratio
   double sum_vol = 0.0;
   for(int i = 2; i <= 21; i++)
      sum_vol += (double)raw.h1[i].tick_volume;
   double avg_vol = sum_vol / 20.0;
   out_features.ict_ob_volume_ratio =
      (avg_vol > 0.0) ? (double)raw.h1[1].tick_volume / avg_vol : 1.0;

   // ۳. Liquidity Pool Distance
   double max_htf = raw.d1[1].high;
   for(int i = 2; i < 51; i++)
     {
      if(raw.d1[i].high > max_htf)
         max_htf = raw.d1[i].high;
     }
   out_features.ict_liquidity_pool_distance =
      MathAbs(max_htf - raw.m15[1].close) / pip_size;

   // ===============================
   // ۴. BOS Strength (Improved Market Structure Break)
   // ===============================

   // گارد ایمنی: H1 باید حداقل 12 کندل داشته باشد
   if(raw.tf_available[4] < 12)
     {
      out_features.ict_bos_strength = 0.0;
     }
   else
     {
      double swing_high = raw.h1[2].high;
      double swing_low  = raw.h1[2].low;

      for(int i = 3; i <= 10 && i < raw.tf_available[4]; i++)
        {
         if(raw.h1[i].high > swing_high)
            swing_high = raw.h1[i].high;

         if(raw.h1[i].low < swing_low)
            swing_low = raw.h1[i].low;
        }

      bool wick_break_up = (raw.h1[1].high > swing_high);
      bool wick_break_dn = (raw.h1[1].low  < swing_low);

      bool close_break_up = (raw.h1[1].close > swing_high);
      bool close_break_dn = (raw.h1[1].close < swing_low);

      double body     = MathAbs(raw.h1[1].close - raw.h1[1].open);
      double avg_body = 0.0;

      for(int i = 2; i <= 6 && i < raw.tf_available[4]; i++)
         avg_body += MathAbs(raw.h1[i].close - raw.h1[i].open);

      avg_body /= 5.0;

      bool displacement = (avg_body > 0.0 && body > avg_body * 1.3);

      bool volume_confirm =
         ((double)raw.h1[1].tick_volume > avg_vol * 0.9);

      bool bos_up = (wick_break_up && close_break_up && displacement);
      bool bos_dn = (wick_break_dn && close_break_dn && displacement);

      // اینجا می‌توانی مقدار ict_bos_strength را بر اساس bos_up/bos_dn تنظیم کنی
      if(bos_up || bos_dn)
         out_features.ict_bos_strength = 100.0;
      else
         out_features.ict_bos_strength = 0.0;
     }
 


// ===============================
// ۵. CHOCH Score (Change of Character)
// ===============================

// گارد ایمنی: M30 باید حداقل 7 کندل داشته باشد
if(raw.tf_available[3] < 7)
{
   out_features.ict_choch_score = 0.0;
}
else
{
   // استخراج Swing ها در M30
   double recent_high = raw.m30[2].high;
   double recent_low  = raw.m30[2].low;

   for(int i = 3; i <= 6 && i < raw.tf_available[3]; i++)
   {
      if(raw.m30[i].high > recent_high)
         recent_high = raw.m30[i].high;

      if(raw.m30[i].low < recent_low)
         recent_low = raw.m30[i].low;
   }

   // بررسی تغییر ساختار
   bool choch_up = (raw.m30[1].close > recent_high);
   bool choch_dn = (raw.m30[1].close < recent_low);

   // تایید با تغییر مومنتوم
   bool momentum_shift =
      MathAbs(raw.m30[1].close - raw.m30[1].open) >
      MathAbs(raw.m30[2].close - raw.m30[2].open) * 0.8;

   


   // خروجی
   if((choch_up || choch_dn) && momentum_shift)
      out_features.ict_choch_score = 100.0;
   else
      out_features.ict_choch_score = 0.0;
}

// ۶. Breaker Zone Distance
out_features.ict_breaker_zone_dist =
   MathAbs(raw.m15[1].close - raw.m15[4].high) / pip_size;

// ۷. Mitigation Percentage
double ob_range = MathAbs(raw.h1[2].high - raw.h1[2].low);
double test_depth =
   (raw.h1[1].low < raw.h1[2].high) ?
   (raw.h1[2].high - raw.h1[1].low) : 0.0;
out_features.ict_mitigation_pct =
   (ob_range > 0.0) ? (test_depth / ob_range) * 100.0 : 0.0;

// ۸. MSS Momentum
out_features.ict_mss_momentum =
   ((raw.m15[1].close - raw.m15[5].close) /
   (raw.m15[5].close + 0.00001)) * 100.0;

// ۹. Balanced Price Range Gap Size
out_features.ict_bpr_gap_size =
   MathAbs(raw.m5[1].open - raw.m5[1].close) / pip_size;

// ۱۰. NWOG Distance
out_features.ict_nwog_dist =
   MathAbs(raw.w1[1].close - raw.m15[1].close) / pip_size;

// ۱۱. NDOG Distance
out_features.ict_ndog_dist =
   MathAbs(raw.d1[1].close - raw.m15[1].close) / pip_size;

// ۱۲. Turtle Soup Volume
out_features.ict_turtle_soup_vol =
   (raw.m15[1].low < raw.m15[13].low) ?
   (double)raw.m15[1].tick_volume : 0.0;

// ۱۳. Judas Swing Size
out_features.ict_judas_swing_size =
   MathAbs(raw.h1[1].high - raw.h1[1].low) / pip_size;

// ۱۴. Premium / Discount Zone
double range_max = raw.h4[1].high;
double range_min = raw.h4[1].low;
for(int i = 2; i < 101; i++)
{
   if(raw.h4[i].high > range_max) range_max = raw.h4[i].high;
   if(raw.h4[i].low  < range_min) range_min = raw.h4[i].low;
}
out_features.ict_premium_discount_zone =
   (range_max - range_min > 0.0) ?
   ((range_max - raw.m15[1].close) /
   (range_max - range_min)) * 100.0 : 50.0;

// ۱۵. HTF POI Proximity
out_features.ict_htf_poi_proximity =
   MathAbs(raw.h4[2].close - raw.m15[1].close) / pip_size;
// exact HTF POI price (H4 reference)
out_features.price_htf_poi = raw.h4[2].close;

// ۱۶. Rejection Block Shadow
double top_shadow =
   raw.h1[1].high - MathMax(raw.h1[1].open, raw.h1[1].close);
double bottom_shadow =
   MathMin(raw.h1[1].open, raw.h1[1].close) - raw.h1[1].low;
out_features.ict_rejection_block_shadow =
   (top_shadow > bottom_shadow) ?
   top_shadow / pip_size : -bottom_shadow / pip_size;

// ۱۷. Prop Block Power
double prop_sign =
   (raw.m30[2].close > raw.m30[2].open) ? 1.0 : -1.0;
out_features.ict_prop_block_power =
   (MathAbs(raw.m30[2].open - raw.m30[2].close) / pip_size) * prop_sign;

// ۱۸. Daily Bias Direction
out_features.ict_daily_bias_dir =
   (raw.d1[1].close > raw.d1[2].close) ? 1.0 : -1.0;

// ۱۹. Equilibrium Distance
double mid   = (range_max + range_min) / 2.0;
double range = range_max - range_min;
if(range <= 0.0)
   out_features.ict_equilibrium_dist = 0.0;
else
   out_features.ict_equilibrium_dist =
      MathAbs(raw.m15[1].close - mid) / range;

// ۲۰. Silver Bullet Volume
MqlDateTime dt;
TimeToStruct(raw.m5[1].time, dt);
int broker_hour = dt.hour;
out_features.ict_silver_bullet_vol =
   (broker_hour == 10 || broker_hour == 16 ||
    broker_hour == 17 || broker_hour == 23) ?
   (double)raw.m5[1].tick_volume : 0.0;
//---------------------------------------------------------
// ---------------------------------------------------------
// 🔥 قیمت‌های OB / FVG / LIQ  (برای استفاده در B3 و B5)
// ---------------------------------------------------------

out_features.price_current = raw.m15[1].close;

// قیمت OB: از H1[2] (بلوک قبلی) — می‌توانی تغییرش بدهی
double ob_high = raw.h1[2].high;
double ob_low  = raw.h1[2].low;
out_features.price_ob = (ob_high + ob_low) / 2.0;

// قیمت وسط FVG: از M15 (همان گپی که در فیچر ۱ حساب کردی)
double fvg_high = raw.m15[3].high;
double fvg_low  = raw.m15[1].low;
out_features.price_fvg_mid = (fvg_high + fvg_low) / 2.0;

// قیمت نقدینگی: سقف/کف ۵۰ کندل D1 (همان max_htf که قبلاً حساب کردی)
out_features.price_liq_level = max_htf;

// نقشه لیکوییدیتی واقعی: session / daily / weekly highs-lows
out_features.price_session_high = MathMax(raw.h1[0].high, raw.h1[1].high);
out_features.price_session_low  = MathMin(raw.h1[0].low, raw.h1[1].low);
out_features.price_daily_high  = raw.d1[1].high;
out_features.price_daily_low   = raw.d1[1].low;
out_features.price_weekly_high = raw.w1[1].high;
out_features.price_weekly_low  = raw.w1[1].low;
out_features.price_breaker_block_high = raw.h1[2].high;
out_features.price_breaker_block_low  = raw.h1[2].low;

//---------------------------------------------------------
// ۲۱. Lance Buying Exhaustion Percentage
double rng_b = 0.0, shd_b = 0.0;
for(int i = 1; i <= 5; i++)
{
   rng_b += (raw.m15[i].high - raw.m15[i].low);
   shd_b += (raw.m15[i].high -
             MathMax(raw.m15[i].open, raw.m15[i].close));
}
out_features.lance_buying_exhaustion_pct =
   (rng_b > 0.0) ? (shd_b / rng_b) * 100.0 : 0.0;

// ۲۲. Lance Selling Exhaustion Percentage
double rng_s = 0.0, shd_s = 0.0;
for(int i = 1; i <= 5; i++)
{
   rng_s += (raw.m15[i].high - raw.m15[i].low);
   shd_s += (MathMin(raw.m15[i].open, raw.m15[i].close) -
             raw.m15[i].low);
}
out_features.lance_selling_exhaustion_pct =
   (rng_s > 0.0) ? (shd_s / rng_s) * 100.0 : 0.0;

// ۲۳. Lance SR Test Count
int count = 0;
double ref_high = raw.m30[1].high;
for(int i = 2; i <= 31; i++)
{
   if(MathAbs(raw.m30[i].high - ref_high) / pip_size < 4.0)
      count++;
}
out_features.lance_sr_test_count = (double)count;

// ۲۴. Lance Candle Progression
double progression = 0.0;
for(int i = 1; i <= 4; i++)
   progression += (raw.m15[i].close - raw.m15[i].open);
out_features.lance_candle_progression = progression / pip_size;

// ۲۵. Lance Complex Pullback Percentage
double impulse_move =
   MathAbs(raw.h1[6].high - raw.h1[3].low);
double pullback_move =
   MathAbs(raw.h1[3].high - raw.h1[1].low);
out_features.lance_complex_pullback_pct =
   (impulse_move > 0.0) ?
   (pullback_move / impulse_move) * 100.0 : 0.0;

// ۲۶. Lance Delta Momentum Velocity
double live_body =
   MathAbs(raw.m5[0].close - raw.m5[0].open);
double sum_prev_bodies = 0.0;
for(int i = 1; i <= 3; i++)
   sum_prev_bodies +=
      MathAbs(raw.m5[i].close - raw.m5[i].open);
double avg_prev_body =
   (sum_prev_bodies / 3.0) + 0.00001;
double velocity_ratio = live_body / avg_prev_body;
out_features.lance_delta_momentum_velocity =
   (raw.m5[0].close > raw.m5[0].open) ?
   velocity_ratio : -velocity_ratio;

// ۲۷. Lance Volume Climax Ratio
double sum_m5_vol = 0.0;
for(int i = 1; i <= 15; i++)
   sum_m5_vol += (double)raw.m5[i].tick_volume;
double avg_m5_vol = (sum_m5_vol / 15.0) + 0.00001;
out_features.lance_volume_climax_ratio =
   (double)raw.m5[0].tick_volume / avg_m5_vol;
//------------------------------------------------------------
// ۲۸. Lance H1 Stop Hunt Fake Breakout
bool hh_hunt =
   (raw.m5[0].high > raw.h1[1].high &&
    raw.m5[0].close < raw.h1[1].high);
bool ll_hunt =
   (raw.m5[0].low < raw.h1[1].low &&
    raw.m5[0].close > raw.h1[1].low);
out_features.lance_h1_stop_hunt_fbo = (hh_hunt || ll_hunt);

//====================================================================
// ۲۹. ICT Micro Structure Break Strength
//====================================================================
if(raw.tf_available[1] >= 11)
{
   double micro_high = raw.m5[1].high;
   double micro_low  = raw.m5[1].low;

   for(int i = 2; i <= 5; i++)
   {
      if(raw.m5[i].high > micro_high) micro_high = raw.m5[i].high;
      if(raw.m5[i].low  < micro_low)  micro_low  = raw.m5[i].low;
   }

   double atr_msb = 0.0;
   for(int i = 1; i <= 10; i++)
      atr_msb += (raw.m5[i].high - raw.m5[i].low);
   atr_msb = (atr_msb / 10.0) + 0.00001;

   double break_up = raw.m5[0].close - micro_high;
   double break_dn = micro_low - raw.m5[0].close;

   if(break_up > 0.0)
      out_features.ict_micro_structure_break_strength =
         break_up / atr_msb;
   else if(break_dn > 0.0)
      out_features.ict_micro_structure_break_strength =
         break_dn / atr_msb;
   else
      out_features.ict_micro_structure_break_strength = 0.0;
}
else
{
   out_features.ict_micro_structure_break_strength = 0.0;
}

//====================================================================
// ۳۰. ICT Displacement Strength
//====================================================================
if(raw.tf_available[1] >= 7)
{
    // کندل [1] = آخرین کندل بسته‌شده (displacement کامل)
    double disp_open  = raw.m5[1].open;
    double disp_close = raw.m5[1].close;
    double disp_high  = raw.m5[1].high;
    double disp_low   = raw.m5[1].low;
    double disp_body  = MathAbs(disp_close - disp_open);
    double disp_range = disp_high - disp_low;

    // lookback از [2] تا [6]
    const int lookback_period = 5;
    double sum_bodies = 0.0;
    double sum_ranges = 0.0;

    for(int i = 2; i <= 2 + lookback_period - 1; i++)
    {
        sum_bodies += MathAbs(raw.m5[i].close - raw.m5[i].open);
        sum_ranges += (raw.m5[i].high - raw.m5[i].low);
    }

    double avg_body  = (sum_bodies / lookback_period) + 0.00001;
    double avg_range = (sum_ranges / lookback_period) + 0.00001;

    double score = 0.0;
    if(disp_range > 0.0)
    {
        double body_ratio  = disp_body  / avg_body;   // وزن ۰.۶
        double range_ratio = disp_range / avg_range;  // وزن ۰.۴

        // body وزن بیشتر دارد: displacement = کندل پر‌بادی
        score = (body_ratio * 0.6) + (range_ratio * 0.4);

        // پنالتی برای کندل‌های wick‌دار (body کم نسبت به range)
        double body_fill = disp_body / disp_range;  // 0..1
        score *= (0.5 + body_fill * 0.5);           // حداکثر ۵۰٪ پنالتی
    }

    // Clamp: [0, 3]
    out_features.ict_displacement_strength =
        MathMax(0.0, MathMin(score, 3.0));
}
else
{
    out_features.ict_displacement_strength = 0.0;
}

//====================================================================
// ۳۱. ICT Liquidity Sweep Reclaim Score
//====================================================================
if(raw.tf_available[1] >= 21)
{
    // محدوده ۲۰ کندل قبلی (بدون کندل فعلی)
    double prev_high = raw.m5[1].high;
    double prev_low  = raw.m5[1].low;

    for(int i = 2; i <= 20; i++)
    {
        if(raw.m5[i].high > prev_high) prev_high = raw.m5[i].high;
        if(raw.m5[i].low  < prev_low)  prev_low  = raw.m5[i].low;
    }

    double cur_high  = raw.m5[0].high;
    double cur_low   = raw.m5[0].low;
    double cur_close = raw.m5[0].close;

    // sweep = wick از سطح رد شد
    bool sweep_up   = (cur_high  > prev_high);
    bool sweep_down = (cur_low   < prev_low);

    // reclaim = close برگشت به داخل محدوده
    bool reclaim_up   = sweep_up   && (cur_close < prev_high);
    bool reclaim_down = sweep_down && (cur_close > prev_low);

    // ATR proxy از ۱۰ کندل
    double atr_proxy = 0.0;
    for(int i = 1; i <= 10; i++)
        atr_proxy += (raw.m5[i].high - raw.m5[i].low);
    atr_proxy = (atr_proxy / 10.0) + 0.00001;

    double score = 0.0;

    // اولویت: قوی‌ترین reclaim (بیشترین فاصله برگشت)
    if(reclaim_up && reclaim_down)
    {
        double dist_up = prev_high - cur_close;
        double dist_dn = cur_close - prev_low;
        if(dist_up >= dist_dn)
            score = dist_up / atr_proxy;
        else
            score = dist_dn / atr_proxy;
    }
    else if(reclaim_up)
    {
        score = (prev_high - cur_close) / atr_proxy;
    }
    else if(reclaim_down)
    {
        score = (cur_close - prev_low) / atr_proxy;
    }

    // Clamp: مقدار معقول بین 0 و 3
    out_features.ict_liquidity_sweep_reclaim_score =
        MathMax(0.0, MathMin(score, 3.0));
}
else
{
    out_features.ict_liquidity_sweep_reclaim_score = 0.0;
}

//====================================================================
// ۳۲. Scalp Breaker Block Rejection Strength
//====================================================================
out_features.scalp_breaker_block_rejection = 0.0;

if(raw.tf_available[1] >= 3 && raw.tf_available[0] >= 2) // M5 و M1
  {
   // فرض: کندل M5[2] به‌عنوان ناحیه‌ی بریکربلاک
   double bb_high = raw.m5[2].high;
   double bb_low  = raw.m5[2].low;

   // کندل فعلی M1
   double m1_high  = raw.m1[0].high;
   double m1_low   = raw.m1[0].low;
   double m1_open  = raw.m1[0].open;
   double m1_close = raw.m1[0].close;

   // آیا قیمت وارد بریکربلاک شده؟
   bool touched_block =
      (m1_high >= bb_low && m1_low <= bb_high);

   if(touched_block)
     {
      // سایه‌ی ریجکشن (برای فروش: سایه‌ی بالا، برای خرید: سایه‌ی پایین)
      double upper_shadow = m1_high - MathMax(m1_open, m1_close);
      double lower_shadow = MathMin(m1_open, m1_close) - m1_low;

      double shadow_size = MathMax(upper_shadow, lower_shadow);
      double block_mid   = (bb_high + bb_low) / 2.0;
      double close_dist  = MathAbs(m1_close - block_mid);

      double norm_shadow = shadow_size / (pip_size + 0.00001);
      double norm_dist   = close_dist / (pip_size + 0.00001);

      // امتیاز نهایی: سایه‌ی قوی + کلوز دور از وسط بلوک
      double raw_score = norm_shadow - norm_dist;
      if(raw_score < 0.0) raw_score = 0.0;

      out_features.scalp_breaker_block_rejection = raw_score;
     }
  }

out_features.scalp_imbalance_fill_speed = 0.0;

if(raw.tf_available[1] >= 6)
{
    // FVG Bullish: کندل[5] و کندل[3]، کندل[4] میانی
    // شرط: high[5] < low[3]  →  gap = low[3] - high[5]
    double fvg_top    = raw.m5[3].low;   // سقف gap = low کندل سوم
    double fvg_bottom = raw.m5[5].high;  // کف gap = high کندل اول
    bool   is_bullish = (fvg_top > fvg_bottom);

    // FVG Bearish: low[5] > high[3]
    double fvg_top_b    = raw.m5[5].low;
    double fvg_bottom_b = raw.m5[3].high;
    bool   is_bearish   = (fvg_top_b > fvg_bottom_b);

    if(is_bullish)
    {
        double gap_size = fvg_top - fvg_bottom;

        // قیمت فعلی تا کجا به داخل gap نفوذ کرده؟
        double current_close = raw.m5[0].close;
        double filled = MathMax(0.0, MathMin(current_close, fvg_top) - fvg_bottom);
        double fill_ratio = filled / (gap_size + 0.00001); // 0..1

        // سرعت: چند کندل طول کشیده (فاصله از کندل[5] تا کندل[0] = 5 کندل)
        int bars_to_fill = 5;
        out_features.scalp_imbalance_fill_speed = fill_ratio / (double)bars_to_fill;
    }
    else if(is_bearish)
    {
        double gap_size = fvg_top_b - fvg_bottom_b;

        double current_close = raw.m5[0].close;
        double filled = MathMax(0.0, fvg_top_b - MathMax(current_close, fvg_bottom_b));
        double fill_ratio = filled / (gap_size + 0.00001);

        int bars_to_fill = 5;
        out_features.scalp_imbalance_fill_speed = fill_ratio / (double)bars_to_fill;
    }
}

//====================================================================
// ۳۴. Scalp Micro CHOCH (M1)
//====================================================================
out_features.scalp_micro_choch_score = 0.0;

if(raw.tf_available[0] >= 6)
  {
   // آخرین سوئینگ‌های ساده روی M1
   double recent_high = raw.m1[2].high;
   double recent_low  = raw.m1[2].low;

   for(int i = 3; i <= 5; i++)
     {
      if(raw.m1[i].high > recent_high) recent_high = raw.m1[i].high;
      if(raw.m1[i].low  < recent_low)  recent_low  = raw.m1[i].low;
     }

   bool choch_up = (raw.m1[0].close > recent_high);
   bool choch_dn = (raw.m1[0].close < recent_low);

   double body_now  = MathAbs(raw.m1[0].close - raw.m1[0].open);
   double body_prev = MathAbs(raw.m1[1].close - raw.m1[1].open);

   bool momentum_shift = (body_now > body_prev * 0.8);

   if((choch_up || choch_dn) && momentum_shift)
      out_features.scalp_micro_choch_score = 1.0; // باینری، بعداً می‌تونیم نرمال کنیم
  }
//====================================================================
// ۳۵. Scalp Orderflow Delta Spike (Micro Delta)
//====================================================================
out_features.scalp_orderflow_delta_spike = 0.0;

if(raw.tf_available[0] >= 25) // M1
  {
   double deltas[25];
   for(int i = 0; i < 25; i++)
     {
      double body = raw.m1[i].close - raw.m1[i].open;
      double vol  = (double)raw.m1[i].tick_volume;
      deltas[i] = (body >= 0 ? vol : -vol);
     }

   double sum_prev = 0.0;
   for(int i = 1; i < 25; i++)
      sum_prev += MathAbs(deltas[i]);

   double avg_prev = (sum_prev / 24.0) + 0.00001;

   double spike = MathAbs(deltas[0]) / avg_prev;
   out_features.scalp_orderflow_delta_spike = spike;
  }
//====================================================================
// ۳۶. Scalp Micro Liquidity Void (M5)
//====================================================================
out_features.scalp_micro_liquidity_void = 0.0;

if(raw.tf_available[1] >= 3) // M5
  {
   double void_size =
      MathAbs(raw.m5[1].high - raw.m5[2].low);

   out_features.scalp_micro_liquidity_void =
      void_size / (pip_size + 0.00001);
  }
//====================================================================
// ۳۷. Scalp Micro Trendline Liquidity (M5)
//====================================================================
out_features.scalp_micro_trendline_liquidity = 0.0;

if(raw.tf_available[1] >= 6)
  {
   double h1 = raw.m5[1].high;
   double h3 = raw.m5[3].high;
   double h5 = raw.m5[5].high;

   double slope = (h5 - h1) / 4.0;
   double expected_h3 = h1 + slope * 2.0;

   double deviation = MathAbs(h3 - expected_h3);

   out_features.scalp_micro_trendline_liquidity =
      1.0 / (deviation + 0.00001);
  }
//====================================================================
// ۳۸. Scalp Volume Imbalance Ratio (M1)
//====================================================================
out_features.scalp_volume_imbalance_ratio = 1.0;

if(raw.tf_available[0] >= 10)
  {
   double buy_vol = 0.0;
   double sell_vol = 0.0;

   for(int i = 0; i < 10; i++)
     {
      double body = raw.m1[i].close - raw.m1[i].open;
      double vol  = (double)raw.m1[i].tick_volume;

      if(body >= 0) buy_vol += vol;
      else          sell_vol += vol;
     }

   if(sell_vol <= 0.0) sell_vol = 0.00001;

   out_features.scalp_volume_imbalance_ratio =
      buy_vol / sell_vol;
  }
//====================================================================
// ۳۹. Scalp Killzone Timing Factor
//====================================================================
out_features.scalp_killzone_factor = 0.7;

MqlDateTime dt_k;
TimeToStruct(raw.m1[0].time, dt_k);

int h = dt_k.hour;

// لندن: 8–11 / نیویورک: 13–16 (به وقت بروکر)
if((h >= 8 && h <= 11) || (h >= 13 && h <= 16))
   out_features.scalp_killzone_factor = 1.0;
//====================================================================
// ۴۰. Scalp Micro OB Mitigation Score (M5)
//====================================================================
out_features.scalp_micro_ob_mitigation = 0.0;

if(raw.tf_available[1] >= 4)
  {
   double ob_high = raw.m5[3].high;
   double ob_low  = raw.m5[3].low;

   double depth =
      (raw.m5[1].low < ob_high) ?
      (ob_high - raw.m5[1].low) : 0.0;

   double ob_range = ob_high - ob_low;

   if(ob_range > 0.0)
     {
      double pct = depth / ob_range;
      out_features.scalp_micro_ob_mitigation = pct;
     }
  }
//====================================================================
// ۴۱. Scalp Equal High/Low Pressure (M5)
//====================================================================
out_features.scalp_equal_high_low_pressure = 0.0;

if(raw.tf_available[1] >= 20)
  {
   int eq_count = 0;

   for(int i = 1; i < 20; i++)
     {
      double diff_h = MathAbs(raw.m5[i].high - raw.m5[1].high) / pip_size;
      double diff_l = MathAbs(raw.m5[i].low  - raw.m5[1].low ) / pip_size;

      if(diff_h < 2.0) eq_count++;
      if(diff_l < 2.0) eq_count++;
     }

   out_features.scalp_equal_high_low_pressure = (double)eq_count;
  }
//====================================================================
// ۴۲. Trend Continuation Imbalance (TCI)
//====================================================================
out_features.regime_tci = 0.0;

if(raw.tf_available[1] >= 6) // M5
{
   double fvg_high = raw.m5[5].high;
   double fvg_low  = raw.m5[3].low;
   double fvg_gap  = MathMax(0.0, fvg_low - fvg_high);

   double mom = MathAbs(raw.m5[1].close - raw.m5[4].close);

   out_features.regime_tci = (fvg_gap / (pip_size+0.00001)) + mom;
}
//====================================================================
// ۴۳. Pullback Quality Score (PQS)
//====================================================================
out_features.regime_pqs = 0.0;

if(raw.tf_available[4] >= 6) // H1
{
   double impulse = MathAbs(raw.h1[6].close - raw.h1[3].close);
   double pullback = MathAbs(raw.h1[3].close - raw.h1[1].close);

   if(impulse > 0.0)
      out_features.regime_pqs = pullback / impulse;
}
//====================================================================
// ۴۴. Trendline Respect Factor (TRF)
//====================================================================
out_features.regime_trf = 0.0;

if(raw.tf_available[1] >= 6) // M5
{
   double h1 = raw.m5[5].low;
   double h2 = raw.m5[3].low;
   double h3 = raw.m5[1].low;

   double slope = (h3 - h1) / 4.0;
   double expected_h2 = h1 + slope * 2.0;

   double dev = MathAbs(h2 - expected_h2);

   out_features.regime_trf = 1.0 / (dev + 0.00001);
}
//====================================================================
// ۴۵. Range Boundary Pressure (RBP)
//====================================================================
out_features.regime_rbp = 0.0;

if(raw.tf_available[3] >= 20) // M30
{
   double ref_high = raw.m30[1].high;
   double ref_low  = raw.m30[1].low;

   int hits_high = 0;
   int hits_low  = 0;

   for(int i=2; i<=20; i++)
   {
      if(MathAbs(raw.m30[i].high - ref_high)/pip_size < 3.0) hits_high++;
      if(MathAbs(raw.m30[i].low  - ref_low )/pip_size < 3.0) hits_low++;
   }

   out_features.regime_rbp = hits_high + hits_low;
}
//====================================================================
// ۴۶. Mean Reversion Strength (MRS)
//====================================================================
out_features.regime_mrs = 0.0;

if(raw.tf_available[1] >= 20) // M5
{
   double mid = (raw.m5[20].high + raw.m5[20].low) / 2.0;
   double dist = MathAbs(raw.m5[1].close - mid);

   out_features.regime_mrs = 1.0 / (dist + 0.00001);
}
//====================================================================
// ۴۷. Micro Equal High/Low Density (MEH/MEL)
//====================================================================
out_features.regime_meh_mel = 0.0;

if(raw.tf_available[1] >= 20) // M5
{
   int eq = 0;

   for(int i=2; i<=20; i++)
   {
      if(MathAbs(raw.m5[i].high - raw.m5[1].high)/pip_size < 2.0) eq++;
      if(MathAbs(raw.m5[i].low  - raw.m5[1].low )/pip_size < 2.0) eq++;
   }

   out_features.regime_meh_mel = eq;
}
//====================================================================
// ۴۸. Stop Cluster Proximity (SCP)
//====================================================================
out_features.regime_scp = 0.0;

if(raw.tf_available[1] >= 20) // M5
{
   double max_high = raw.m5[1].high;
   double min_low  = raw.m5[1].low;

   for(int i=2; i<=20; i++)
   {
      if(raw.m5[i].high > max_high) max_high = raw.m5[i].high;
      if(raw.m5[i].low  < min_low ) min_low  = raw.m5[i].low;
   }

   double dist_high = MathAbs(raw.m5[1].close - max_high)/pip_size;
   double dist_low  = MathAbs(raw.m5[1].close - min_low )/pip_size;

   out_features.regime_scp = 1.0 / (MathMin(dist_high, dist_low) + 0.00001);
}
//====================================================================
// ۴۹. Reversal Absorption Volume (RAV)
//====================================================================
out_features.regime_rav = 0.0;

if(raw.tf_available[1] >= 10) // M5
{
   double vol_now = (double)raw.m5[1].tick_volume;

   double avg_vol = 0.0;
   for(int i=2; i<=10; i++)
      avg_vol += (double)raw.m5[i].tick_volume;

   avg_vol /= 9.0;

   out_features.regime_rav = vol_now / (avg_vol + 0.00001);
}

//====================================================================
// ۵۰. Shock Candle Anomaly Index (SCAI)
//====================================================================
out_features.regime_scai = 0.0;

if(raw.tf_available[1] >= 10) // M5
{
   double range_now = raw.m5[1].high - raw.m5[1].low;
   double vol_now   = (double)raw.m5[1].tick_volume;

   double avg_range = 0.0;
   double avg_vol   = 0.0;

   for(int i=2; i<=10; i++)
   {
      avg_range += (raw.m5[i].high - raw.m5[i].low);
      avg_vol   += (double)raw.m5[i].tick_volume;
   }

   avg_range /= 9.0;
   avg_vol   /= 9.0;

   double r_ratio = range_now / (avg_range + 0.00001);
   double v_ratio = vol_now   / (avg_vol   + 0.00001);

   out_features.regime_scai = (r_ratio + v_ratio) / 2.0;
}


//====================================================================
// ۵۱. Pullback Completion Percent
//====================================================================
out_features.pullback_completion_percent = 0.0;

if(raw.tf_available[4] >= 6) // H1
{
   double impulse = MathAbs(raw.h1[6].close - raw.h1[3].close);
   double pullback = MathAbs(raw.h1[3].close - raw.h1[1].close);

   if(impulse > 0.0)
   {
      double pct = (pullback / impulse) * 100.0;
      out_features.pullback_completion_percent =
         MathMax(0.0, MathMin(pct, 100.0));
   }
}

//====================================================================
// ۵۲. Pullback Zone Alignment Score
//====================================================================
out_features.pullback_zone_alignment_score = 0.0;

if(raw.tf_available[4] >= 3 && raw.tf_available[2] >= 4)
{
   double ob_high = raw.h1[2].high;
   double ob_low  = raw.h1[2].low;
   double ob_mid  = (ob_high + ob_low) / 2.0;

   double fvg_mid = (raw.m15[3].high + raw.m15[1].low) / 2.0;
   double liq_ref = raw.d1[1].high;

   double close_price = raw.m15[1].close;

   double dist_ob  = MathAbs(close_price - ob_mid) / (pip_size + 0.00001);
   double dist_fvg = MathAbs(close_price - fvg_mid) / (pip_size + 0.00001);
   double dist_liq = MathAbs(close_price - liq_ref) / (pip_size + 0.00001);

   double min_dist = MathMin(dist_ob, MathMin(dist_fvg, dist_liq));

   out_features.pullback_zone_alignment_score =
      1.0 / (1.0 + min_dist);
}

//====================================================================
// ۵۳. Pullback Rejection Strength Percent
//====================================================================
out_features.pullback_rejection_strength_percent = 0.0;

if(raw.tf_available[2] >= 2) // M15
{
   double range = raw.m15[1].high - raw.m15[1].low;
   if(range > 0.0)
   {
      double upper_shadow = raw.m15[1].high - MathMax(raw.m15[1].open, raw.m15[1].close);
      double lower_shadow = MathMin(raw.m15[1].open, raw.m15[1].close) - raw.m15[1].low;
      double shadow = MathMax(upper_shadow, lower_shadow);

      double pct = (shadow / range) * 100.0;
      out_features.pullback_rejection_strength_percent =
         MathMax(0.0, MathMin(pct, 100.0));
   }
}

//====================================================================
// ۵۴. Pullback Extreme Depth Risk Percent
//====================================================================
out_features.pullback_extreme_depth_risk_percent = 0.0;

if(raw.tf_available[4] >= 6) // H1
{
   double impulse = MathAbs(raw.h1[6].close - raw.h1[3].close);
   double pullback = MathAbs(raw.h1[3].close - raw.h1[1].close);

   if(impulse > 0.0)
   {
      double ratio_pct = (pullback / impulse) * 100.0;

      if(ratio_pct > 100.0)
         out_features.pullback_extreme_depth_risk_percent =
            MathMin(ratio_pct - 100.0, 100.0);
      else
         out_features.pullback_extreme_depth_risk_percent = 0.0;
   }
}

//====================================================================
// ۵۵. Pullback Structure Cleanliness Score
//====================================================================
out_features.pullback_structure_cleanliness_score = 0.0;

if(raw.tf_available[1] >= 6) // M5
{
   int clean_count = 0;
   int total_pairs = 0;

   for(int i = 1; i <= 4; i++)
   {
      double high_a = raw.m5[i].high;
      double low_a  = raw.m5[i].low;
      double high_b = raw.m5[i+1].high;
      double low_b  = raw.m5[i+1].low;

      bool overlap = !(low_a > high_b || low_b > high_a);

      total_pairs++;
      if(!overlap)
         clean_count++;
   }

   if(total_pairs > 0)
      out_features.pullback_structure_cleanliness_score =
         (double)clean_count / (double)total_pairs;
}

//====================================================================
// ۵۶. Pullback Time Decay Score
//====================================================================
out_features.pullback_time_decay_score = 0.0;

if(raw.tf_available[4] >= 6) // H1
{
   // بر اساس داده واقعی موجود در این تابع، طول impulse و pullback
   // به‌صورت پنجره‌های ثابت ۳ کندلی در نظر گرفته می‌شود
   double impulse_bars  = 3.0; // [6] تا [3]
   double pullback_bars = 2.0; // [3] تا [1]

   out_features.pullback_time_decay_score =
      pullback_bars / (impulse_bars + 0.00001);
}

//====================================================================
// ۵۷. Pullback Target Hit Score
//====================================================================
out_features.pullback_target_hit_score = 0.0;

if(raw.tf_available[4] >= 3 && raw.tf_available[2] >= 2)
{
   double ob_high = raw.h1[2].high;
   double ob_low  = raw.h1[2].low;
   double m15_high = raw.m15[1].high;
   double m15_low  = raw.m15[1].low;

   bool hit_ob =
      (m15_high >= ob_low && m15_low <= ob_high);

   double fvg_top = raw.m15[3].high;
   double fvg_bot = raw.m15[1].low;
   double fvg_mid = (fvg_top + fvg_bot) / 2.0;

   bool hit_fvg_mid =
      (m15_low <= fvg_mid && m15_high >= fvg_mid);

   double liq_level = raw.d1[1].high;
   bool hit_liq =
      (m15_high >= liq_level && m15_low <= liq_level);

   int hit_count = 0;
   if(hit_ob)      hit_count++;
   if(hit_fvg_mid) hit_count++;
   if(hit_liq)     hit_count++;

   out_features.pullback_target_hit_score = (double)hit_count / 3.0;
}

//====================================================================
// ۵۸. Pullback Post Touch Displacement Score
//====================================================================
out_features.pullback_post_touch_displacement_score = 0.0;

if(raw.tf_available[1] >= 7) // M5
{
   double disp_open  = raw.m5[1].open;
   double disp_close = raw.m5[1].close;
   double disp_body  = MathAbs(disp_close - disp_open);

   double avg_body = 0.0;
   for(int i = 2; i <= 6; i++)
      avg_body += MathAbs(raw.m5[i].close - raw.m5[i].open);

   avg_body = (avg_body / 5.0) + 0.00001;

   out_features.pullback_post_touch_displacement_score =
      disp_body / avg_body;
}

//====================================================================
// ۵۹. Pullback Invalidity Proximity Percent
//====================================================================
out_features.pullback_invalidity_proximity_percent = 0.0;

if(raw.tf_available[4] >= 3) // H1
{
   double ob_high = raw.h1[2].high;
   double ob_low  = raw.h1[2].low;
   double ob_range = ob_high - ob_low;

   if(ob_range > 0.0)
   {
      double close_price = raw.h1[1].close;
      double dist_to_high = MathAbs(close_price - ob_high);
      double dist_to_low  = MathAbs(close_price - ob_low);
      double nearest_dist = MathMin(dist_to_high, dist_to_low);

      double proximity = 100.0 - ((nearest_dist / ob_range) * 100.0);
      out_features.pullback_invalidity_proximity_percent =
         MathMax(0.0, MathMin(proximity, 100.0));
   }
}

//====================================================================
// ۶۰. Pullback Internal Chop Score
//====================================================================
out_features.pullback_internal_chop_score = 0.0;

if(raw.tf_available[1] >= 6) // M5
{
   int chop_count = 0;
   int transitions = 0;

   for(int i = 1; i <= 4; i++)
   {
      double dir_a = raw.m5[i].close - raw.m5[i].open;
      double dir_b = raw.m5[i+1].close - raw.m5[i+1].open;

      if((dir_a > 0.0 && dir_b < 0.0) || (dir_a < 0.0 && dir_b > 0.0))
         chop_count++;

      transitions++;
   }

   if(transitions > 0)
      out_features.pullback_internal_chop_score =
         (double)chop_count / (double)transitions;
}
// -----------------------------
// قیمت‌های مرجع برای زون‌ها (B3/B5)
// -----------------------------
out_features.price_ob        = raw.h1[2].open;   // یا high/low طبق تعریف OB خودت
out_features.price_fvg_mid   = (raw.m15[3].high + raw.m15[1].low) / 2.0;
out_features.price_liq_level = raw.d1[1].high;   // مثلاً سقف نقدینگی روز

}  // پایان تابع CBrain::ExtractFeatures



//+------------------------------------------------------------------+
//| کمکی: تشخیص نماد کریپتو                                          |
//+------------------------------------------------------------------+
bool IsCryptoSymbol(string symbol)
  {
   StringToUpper(symbol);   // ← رشته را درجا uppercase می‌کند

   if(StringFind(symbol, "BTC")  != -1) return true;
   if(StringFind(symbol, "BITCOIN") != -1) return true;
   if(StringFind(symbol, "ETH")  != -1) return true;
   if(StringFind(symbol, "SOL")  != -1) return true;
   if(StringFind(symbol, "XRP")  != -1) return true;
   if(StringFind(symbol, "AVALANCH")  != -1) return true;
   if(StringFind(symbol, "TRON")  != -1) return true;
   if(StringFind(symbol, "DOGECOIN")  != -1) return true;
   return false;
  }

//+------------------------------------------------------------------+
//| کمکی: بررسی بسته بودن بازار فارکس (بر اساس روز/ساعت سرور)       |
//+------------------------------------------------------------------+
bool IsForexMarketClosed(const MqlDateTime &t)
  {
   if(t.day_of_week == 0 || t.day_of_week == 6)
      return true;

   if(t.day_of_week == 5 && t.hour >= 23)
      return true;

   if(t.day_of_week == 1 && t.hour < 1)
      return true;

   return false;
  }

//+------------------------------------------------------------------+
//| کمکی: انتقال خروجی واحد ۳ به ساخت ستاپ واحد ۴                   |
//+------------------------------------------------------------------+
double GetUnit3ExecutionDistancePips(const StrategyDecision &decision,
                                      const int mode)
  {
   double base_pips = (mode == 0) ? 12.0 : 8.0;
   base_pips += (decision.policy_confidence > 0.0 ? 8.0 * decision.policy_confidence : 0.0);

   if(decision.state_machine_state == SW_SM_STATE_READY)
      base_pips *= 0.95;
   else if(decision.state_machine_state == SW_SM_STATE_MONITOR)
      base_pips *= 1.05;

   return MathMax(6.0, MathMin(40.0, base_pips));
  }

bool ApplyUnit3SwingLevels(const StrategyDecision &decision, TradeSetup &setup)
  {
   bool has_valid_unit3_swing_signal = (decision.swing_valid_setup &&
                                        decision.swing_direction != 0 &&
                                        decision.swing_entry_price > 0.0 &&
                                        decision.swing_tp1_price > 0.0);

   if(!has_valid_unit3_swing_signal)
      return false;

   if(decision.swing_setup_state == SW_SETUP_STATE_INVALID ||
      decision.swing_setup_state == SW_SETUP_STATE_POTENTIAL)
      return false;

   if(decision.swing_entry_price <= 0.0)
      return false;

   double tp_level = decision.swing_tp1_price;
   if(tp_level <= 0.0 && decision.swing_tp2_price > 0.0)
      tp_level = decision.swing_tp2_price;
   if(tp_level <= 0.0 && decision.swing_tp3_price > 0.0)
      tp_level = decision.swing_tp3_price;

   if(tp_level <= 0.0)
      return false;

   if((setup.trade_type == ORDER_TYPE_BUY && tp_level <= decision.swing_entry_price) ||
      (setup.trade_type == ORDER_TYPE_SELL && tp_level >= decision.swing_entry_price))
      return false;

   setup.entry_price = decision.swing_entry_price;
   setup.tp          = tp_level;

   // Unit 4 owns stop-loss calculation. Unit 3 only provides entry and TP levels.
   return true;
  }

//+------------------------------------------------------------------+
//|                         UNIT4
//| واحد ۴: ساخت ستاپ اولیه بر اساس خروجی متفکر استراتژی            |
//+------------------------------------------------------------------+
void CBrain::ProcessSetupGeneration(const StrategyDecision &decision, const SymbolPackage &raw)
{
   static datetime last_unit4_log = 0;
   int UNIT4_LOG_INTERVAL = 30;

   // --- فیلتر زمان و نوع نماد (تعطیلی فارکس / بازه‌های ممنوعه)
   MqlDateTime t;
   TimeToStruct(TimeCurrent(), t);

   bool is_crypto = IsCryptoSymbol(decision.symbol);

   static datetime last_timefilter_log = 0;
   int TIMEFILTER_LOG_INTERVAL = 30;

   static datetime last_empty_symbol_log = 0;
   int EMPTY_SYMBOL_LOG_INTERVAL = 30;

   if(StringLen(decision.symbol) == 0)
   {
      if(LOG_UNIT4_STATUS && TimeCurrent() - last_empty_symbol_log >= EMPTY_SYMBOL_LOG_INTERVAL)
      {
         last_empty_symbol_log = TimeCurrent();
         Print("⛔ [UNIT4] نماد خالی از واحد ۳ دریافت شد. ستاپ ساخته نشد (symbol empty).");
      }
      return;
   }

   if(!is_crypto && IsForexMarketClosed(t))
   {
      if(LOG_UNIT4_STATUS && TimeCurrent() - last_timefilter_log >= TIMEFILTER_LOG_INTERVAL)
      {
         last_timefilter_log = TimeCurrent();
         Print("⛔ [UNIT4] بازار فارکس بسته است. ستاپ برای نماد ", decision.symbol, " ساخته نشد.");
      }
      return;
   }

   if(!is_crypto && (t.hour >= 23 || t.hour < 1))
   {
      if(LOG_UNIT4_STATUS && TimeCurrent() - last_timefilter_log >= TIMEFILTER_LOG_INTERVAL)
      {
         last_timefilter_log = TimeCurrent();
         Print("⛔ [UNIT4] خارج از ساعت مجاز معامله. ستاپ برای نماد ", decision.symbol, " ساخته نشد.");
      }
      return;
   }

   bool has_unit3_setup_request = (decision.decision == DECISION_PREPARE_BUY ||
                                   decision.decision == DECISION_PREPARE_SELL);

   // --- گارد ضد اسپم
   static datetime last_prev_pending_log = 0;
   static datetime last_prev_active_log  = 0;
   static datetime last_spam_gap_log     = 0;
   int PREV_STATE_LOG_INTERVAL = 10;
   int SPAM_GAP_LOG_INTERVAL   = 10;

   int last_index = -1;
   for(int i = ArraySize(m_setup_pool) - 1; i >= 0; i--)
   {
      if(m_setup_pool[i].symbol == decision.symbol)
      {
         last_index = i;
         break;
      }
   }

   if(last_index != -1)
   {
      TradeSetup last = m_setup_pool[last_index];

      if(last.state == STATE_PENDING)
      {
         if(LOG_UNIT4_STATUS && TimeCurrent() - last_prev_pending_log >= PREV_STATE_LOG_INTERVAL)
         {
            last_prev_pending_log = TimeCurrent();
            Print("⛔ [UNIT4] ستاپ جدید ساخته نشد: ستاپ قبلی هنوز PENDING است. Symbol=", decision.symbol);
         }
         return;
      }

      if(last.state == STATE_ACTIVE)
      {
         bool stale_active = (!last.open_reported &&
                              last.opened_time == 0 &&
                              last.opened_price <= 0.0 &&
                              last.position_ticket == 0 &&
                              last.order_ticket == 0 &&
                              last.deal_ticket == 0 &&
                              TimeCurrent() - last.created_time > 30);

         if(stale_active)
         {
            if(LOG_UNIT4_STATUS)
            {
               Print("⚠️ [UNIT4] Ignoring stale ACTIVE setup and allowing new setup. Symbol=", decision.symbol,
                     " ID=", last.setup_id,
                     " age=", TimeCurrent() - last.created_time, "s");
            }
         }
         else
         {
            if(LOG_UNIT4_STATUS && TimeCurrent() - last_prev_active_log >= PREV_STATE_LOG_INTERVAL)
            {
               last_prev_active_log = TimeCurrent();
               Print("⛔ [UNIT4] ستاپ جدید ساخته نشد: ستاپ قبلی ACTIVE است. Symbol=", decision.symbol);
            }
            return;
         }
      }

      if(TimeCurrent() - last.created_time < 10)
      {
         if(LOG_UNIT4_STATUS && TimeCurrent() - last_spam_gap_log >= SPAM_GAP_LOG_INTERVAL)
         {
            last_spam_gap_log = TimeCurrent();
            Print("⛔ [UNIT4] جلوگیری از اسپم: فاصله زمانی کافی از ستاپ قبلی نگذشته. Symbol=", decision.symbol);
         }
         return;
      }
   }

   if(decision.decision == DECISION_FORCE_CLOSE)
      return;

   // --- گارد نهایی فعال‌سازی ستاپ
   static datetime last_no_signal_log = 0;
   int NO_SIGNAL_LOG_INTERVAL = 30;

   if(!has_unit3_setup_request)
   {
      if(LOG_UNIT4_STATUS && TimeCurrent() - last_no_signal_log >= NO_SIGNAL_LOG_INTERVAL)
      {
         last_no_signal_log = TimeCurrent();
         Print("⛔ [UNIT4] هیچ درخواست ستاپ از Unit 3 دریافت نشد. ستاپ ساخته نشد. Symbol=", decision.symbol);
      }
      return;
   }

   int mode = 0;

   // --- محدودیت‌های Mode
   int max_active  = 3;
   int max_pending = 4;

   int active_count  = 0;
   int pending_count = 0;

   for(int i = 0; i < ArraySize(m_setup_pool); i++)
   {
      if(m_setup_pool[i].symbol != decision.symbol)
         continue;

      if(m_setup_pool[i].setup_mode != mode)
         continue;

      if(m_setup_pool[i].state == STATE_ACTIVE)
         active_count++;

      if(m_setup_pool[i].state == STATE_PENDING)
         pending_count++;

      if(LOG_UNIT4_STATUS && TimeCurrent() - last_unit4_log >= UNIT4_LOG_INTERVAL)
      {
         last_unit4_log = TimeCurrent();

         int queued_count = 0;
         for(int j = 0; j < ArraySize(m_setup_pool); j++)
         {
            if(m_setup_pool[j].symbol != decision.symbol) continue;
            if(m_setup_pool[j].setup_mode != mode) continue;
            if(m_setup_pool[j].state == STATE_QUEUED) queued_count++;
         }

         Print("📊 [UNIT4 STATUS] نماد: ", decision.symbol,
               " | Mode: ", (mode == 0 ? "Swing" : "Scalp"),
               " | ACTIVE: ", active_count,
               " | PENDING: ", pending_count,
               " | QUEUED: ", queued_count);
      }
   }

   double point    = SymbolInfoDouble(decision.symbol, SYMBOL_POINT);
   int    digits   = (int)SymbolInfoInteger(decision.symbol, SYMBOL_DIGITS);
   double pip_size = (digits == 3 || digits == 5) ? 10.0 * point : point;

   // --- ساخت و مقداردهی ستاپ جدید
   TradeSetup new_setup;
   m_id_counter++;

   new_setup.setup_id   = m_id_counter;
   new_setup.symbol     = decision.symbol;
   new_setup.setup_mode = mode;

   new_setup.position_ticket        = 0;
   new_setup.order_ticket           = 0;
   new_setup.deal_ticket            = 0;

   new_setup.opened_time            = 0;
   new_setup.closed_time            = 0;
   new_setup.opened_price           = 0.0;
   new_setup.closed_price           = 0.0;

   new_setup.requested_volume       = 0.0;
   new_setup.filled_volume          = 0.0;
   new_setup.closed_volume          = 0.0;

   new_setup.realized_profit        = 0.0;
   new_setup.commission             = 0.0;
   new_setup.swap                   = 0.0;
   new_setup.fees                   = 0.0;

   new_setup.close_reason           = CLOSE_REASON_NONE;
   new_setup.last_management_action = MANAGE_NONE;
   new_setup.last_event             = EXEC_EVENT_CREATED;

   new_setup.management_count       = 0;
   new_setup.break_even_applied     = false;
   new_setup.risk_free_applied      = false;
   new_setup.partial_close_applied  = false;
   new_setup.partial_close_count    = 0;

   new_setup.sent_to_executor       = false;
   new_setup.early_exit_sent        = false;
   new_setup.open_reported          = false;
   new_setup.close_reported         = false;
   new_setup.is_recovered           = false;
   new_setup.is_closed_final        = false;

   new_setup.executor_retcode       = 0;
   new_setup.executor_retmsg        = "";
   new_setup.executor_note          = "";

   new_setup.trade_type = (decision.decision == DECISION_PREPARE_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;

   double current_close = raw.m1[0].close;
   new_setup.entry_price = (decision.swing_entry_price > 0.0) ? decision.swing_entry_price : current_close;

   if(new_setup.entry_price <= 0.0)
   {
      if(LOG_UNIT4_STATUS)
         Print("⛔ [UNIT4] ستاپ رد شد: قیمت ورود معتبر نبود. symbol=", new_setup.symbol);
      return;
   }

   bool unit3_levels_applied = ApplyUnit3SwingLevels(decision, new_setup);

   if(!unit3_levels_applied)
   {
      double fallback_pips = 25.0;
      double fallback_distance = fallback_pips * pip_size;
      if(new_setup.trade_type == ORDER_TYPE_BUY)
         new_setup.tp = new_setup.entry_price + fallback_distance;
      else
         new_setup.tp = new_setup.entry_price - fallback_distance;
   }

   bool is_buy = (new_setup.trade_type == ORDER_TYPE_BUY);
   new_setup.sl = ResolveUnit4SwingSL(raw, new_setup.entry_price, is_buy);
   if(new_setup.sl <= 0.0)
   {
      double fallback_sl_pips = 20.0;
      double fallback_sl_distance = fallback_sl_pips * pip_size;
      new_setup.sl = is_buy
            ? new_setup.entry_price - fallback_sl_distance
            : new_setup.entry_price + fallback_sl_distance;
   }

   // --- اصلاح بر اساس StopLevel
   int    stopLevel  = (int)SymbolInfoInteger(new_setup.symbol, SYMBOL_TRADE_STOPS_LEVEL);
   double stop_point = SymbolInfoDouble(new_setup.symbol, SYMBOL_POINT);
   double stopDist   = stopLevel * stop_point;

   double bid = SymbolInfoDouble(new_setup.symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(new_setup.symbol, SYMBOL_ASK);

   double min_sl_pips = 20.0;
   double min_sl_distance = min_sl_pips * pip_size;

   if(new_setup.trade_type == ORDER_TYPE_BUY)
   {
      double stop_level_sl = bid - stopDist;
      double min_price_sl = new_setup.entry_price - min_sl_distance;
      new_setup.sl = MathMin(new_setup.sl, stop_level_sl);
      if(new_setup.sl > min_price_sl)
         new_setup.sl = min_price_sl;
   }
   else
   {
      double stop_level_sl = ask + stopDist;
      double min_price_sl = new_setup.entry_price + min_sl_distance;
      new_setup.sl = MathMax(new_setup.sl, stop_level_sl);
      if(new_setup.sl < min_price_sl)
         new_setup.sl = min_price_sl;
   }

   double min_tp_pips = 15.0;
   double min_tp_dist = min_tp_pips * pip_size;

   if(new_setup.trade_type == ORDER_TYPE_BUY)
   {
      if(new_setup.tp - new_setup.entry_price < min_tp_dist)
         new_setup.tp = new_setup.entry_price + min_tp_dist;
   }
   else
   {
      if(new_setup.entry_price - new_setup.tp < min_tp_dist)
         new_setup.tp = new_setup.entry_price - min_tp_dist;
   }

   new_setup.volume_modifier = 1.0;

   new_setup.unit3_setup_state = decision.swing_setup_state;
   new_setup.unit3_archetype = decision.swing_setup_archetype;
   new_setup.unit3_failure_mode = decision.swing_failure_mode;
   new_setup.unit3_direction = decision.swing_direction;
   new_setup.unit3_rr_estimate = decision.swing_rr_estimate;
   new_setup.unit3_policy_confidence = decision.policy_confidence;
   new_setup.unit3_valid_setup = decision.swing_valid_setup;
   new_setup.unit3_state_machine_state = decision.state_machine_state;
   new_setup.unit3_scenario_label = (StringLen(decision.state_scenario.thesis) > 0 ? decision.state_scenario.thesis : decision.policy_reason);
   new_setup.unit3_pattern_label = (decision.swing_direction > 0 ? "ICT long" : (decision.swing_direction < 0 ? "ICT short" : "ICT neutral"));
   new_setup.unit3_management_note = (decision.swing_sl_price > 0.0 && decision.swing_tp1_price > 0.0 ? "unit3_invalidation_stack" : "fallback_unit4_levels");
   new_setup.unit3_risk_narrative = decision.policy_reason;
   new_setup.unit3_execution_narrative = (StringLen(decision.state_scenario.thesis) > 0 ? decision.state_scenario.thesis : decision.policy_reason);

   // --- وضعیت اولیه
   if(pending_count < max_pending)
      new_setup.state = STATE_PENDING;
   else
      new_setup.state = STATE_QUEUED;

   new_setup.created_time            = TimeCurrent();
   new_setup.last_state_change_time  = new_setup.created_time;
   new_setup.log_msg                 = "unit4|setup_created|action=" +
                                       ((decision.decision == DECISION_PREPARE_BUY) ? "BUY" : "SELL");

   // --- مشخصات زمانی و سشن
   MqlDateTime time_struct;
   TimeToStruct(TimeCurrent(), time_struct);

   new_setup.setup_day_of_week = (time_struct.day_of_week == 0) ? 7 : time_struct.day_of_week;

   int s_hour = time_struct.hour;
   if(s_hour >= 0 && s_hour < 8)
      new_setup.setup_session = "ASIA";
   else if(s_hour >= 8 && s_hour < 13)
      new_setup.setup_session = "LONDON";
   else if(s_hour >= 13 && s_hour < 18)
      new_setup.setup_session = "NEWYORK";
   else
      new_setup.setup_session = "ROLLOVER";

   string state_str = (new_setup.state == STATE_ACTIVE  ? "ACTIVE"  :
                      (new_setup.state == STATE_PENDING ? "PENDING" : "QUEUED"));

   Print("🎯 [واحد ۴ - تولید ستاپ] ستاپ جدید ایجاد شد! ID: ", new_setup.setup_id,
         " | نماد: ", new_setup.symbol,
         " | نوع: ", (new_setup.trade_type == ORDER_TYPE_BUY ? "Buy" : "Sell"),
         " | قیمت ورود: ", DoubleToString(new_setup.entry_price, digits),
         " | وضعیت اولیه: ", state_str);

   int old_size = ArraySize(m_setup_pool);
   ArrayResize(m_setup_pool, old_size + 1);
   m_setup_pool[old_size] = new_setup;

   LogSetupToCSV(new_setup);
   // Passive taps: record Unit3/Unit4 outputs for research
   TapUnit3(new_setup);
   TapUnit4(new_setup);
}


//+------------------------------------------------------------------+
//| واحد ۴: سنجش اعتبار ستاپ برای ورود (QUEUED / PENDING)           |
//+------------------------------------------------------------------+
bool CBrain::IsSetupStillValidForEntry(const TradeSetup &setup,
                                       const FeaturesPayload &features)
  {
//  if(setup.trade_type == 0) // Buy
//     {
//      if(features.lance_buying_exhaustion_pct > 95.0 ||                          شرط ریجکت شدن معاملات اسکلپ 
//         features.lance_buying_exhaustion_pct < 5.0)
//         return false;
//     }
//   else // Sell
//     {
//      if(features.lance_selling_exhaustion_pct > 95.0 ||
//         features.lance_selling_exhaustion_pct < 5.0)
//         return false;
//     }

   if(setup.unit3_setup_state == SW_SETUP_STATE_INVALID ||
      setup.unit3_setup_state == SW_SETUP_STATE_MISSED ||
      setup.unit3_setup_state == SW_SETUP_STATE_EXPIRED ||
      !setup.unit3_valid_setup)
      return false;

   if(setup.unit3_failure_mode == SW_FAILURE_INVALIDATION_WRONG_SIDE ||
      setup.unit3_failure_mode == SW_FAILURE_WEAK_LIQUIDITY_EVENT ||
      setup.unit3_failure_mode == SW_FAILURE_WEAK_ENTRY_TRIGGER ||
      setup.unit3_failure_mode == SW_FAILURE_LATE_ENTRY ||
      setup.unit3_failure_mode == SW_FAILURE_INVALIDATION_TOO_WIDE)
      return false;

   if(setup.unit3_state_machine_state == SW_SM_STATE_REJECTED)
      return false;

   return true;
  }


      // MonitorAndEnforceRules(features);      این خط در یکی از رفع ارورها اضافه شده بود
     
  
//+------------------------------------------------------------------+
//| واحد ۴: پیگیری سرنوشت، پایش لایو مارکت، ریجکت و خروج پیش از موعد |
//+------------------------------------------------------------------+
void CBrain::MonitorAndEnforceRules(const FeaturesPayload &features)
{
   double current_bid   = SymbolInfoDouble(features.symbol, SYMBOL_BID);
   double current_ask   = SymbolInfoDouble(features.symbol, SYMBOL_ASK);
   double current_price = (current_bid + current_ask) / 2.0;

   int size = ArraySize(m_setup_pool);

   static datetime last_monitor_log = 0;
   int MONITOR_LOG_INTERVAL = 20;

   for(int i = 0; i < size; i++)
   {
      // ---------------------------------------------------------
      // گارد شماره ۱: ستاپ معیوب با نماد خالی
      // ---------------------------------------------------------
      if(StringLen(m_setup_pool[i].symbol) == 0)
      {
         if(m_setup_pool[i].state != STATE_REJECTED)
         {
            m_setup_pool[i].state                  = STATE_REJECTED;
            m_setup_pool[i].last_state_change_time = TimeCurrent();
            m_setup_pool[i].last_event             = EXEC_EVENT_REJECTED;
            m_setup_pool[i].log_msg                = "ریجکت ستاپ معیوب: نماد خالی/نامعتبر.";

            if(TimeCurrent() - last_monitor_log >= MONITOR_LOG_INTERVAL)
            {
               last_monitor_log = TimeCurrent();
               Print("❌ [UNIT4] ستاپ معیوب با نماد خالی ریجکت شد. ID=", m_setup_pool[i].setup_id);
            }

            LogSetupToCSV(m_setup_pool[i]);
         }
         continue;
      }

      // ---------------------------------------------------------
      // فقط ستاپ‌های مربوط به همین نماد
      // ---------------------------------------------------------
      if(m_setup_pool[i].symbol != features.symbol)
         continue;

      // ---------------------------------------------------------
      // لایه ۰: مدیریت ستاپ‌های QUEUED
      // ---------------------------------------------------------
      if(m_setup_pool[i].state == STATE_QUEUED)
      {
         bool block_by_same_mode = false;

         for(int j = 0; j < size; j++)
         {
            if(j == i) continue;
            if(m_setup_pool[j].symbol != features.symbol) continue;
            if(m_setup_pool[j].setup_mode != m_setup_pool[i].setup_mode) continue;

            if(m_setup_pool[j].state == STATE_PENDING ||
               m_setup_pool[j].state == STATE_ACTIVE)
            {
               block_by_same_mode = true;
               break;
            }
         }

         if(block_by_same_mode)
            continue;

         if(!IsSetupStillValidForEntry(m_setup_pool[i], features))
         {
            m_setup_pool[i].state                  = STATE_REJECTED;
            m_setup_pool[i].last_state_change_time = TimeCurrent();
            m_setup_pool[i].last_event             = EXEC_EVENT_REJECTED;
            m_setup_pool[i].log_msg                = "ریجکت ستاپ در صف: شرایط ورود معتبر نبود.";

            if(TimeCurrent() - last_monitor_log >= MONITOR_LOG_INTERVAL)
            {
               last_monitor_log = TimeCurrent();
               Print("❌ [UNIT4] ستاپ QUEUED ریجکت شد. ID=", m_setup_pool[i].setup_id);
            }

            LogSetupToCSV(m_setup_pool[i]);
            continue;
         }

         m_setup_pool[i].state                  = STATE_PENDING;
         m_setup_pool[i].last_state_change_time = TimeCurrent();
         m_setup_pool[i].last_event             = EXEC_EVENT_NONE;
         m_setup_pool[i].log_msg                = "ارتقا از QUEUED به PENDING.";

         if(TimeCurrent() - last_monitor_log >= MONITOR_LOG_INTERVAL)
         {
            last_monitor_log = TimeCurrent();
            Print("📥 [UNIT4] ستاپ ID=", m_setup_pool[i].setup_id, " → PENDING");
         }

         LogSetupToCSV(m_setup_pool[i]);
         continue;
      }

      // ---------------------------------------------------------
      // لایه ۱: مدیریت ستاپ‌های PENDING
      // ---------------------------------------------------------
      if(m_setup_pool[i].state == STATE_PENDING)
      {
         bool time_out    = (TimeCurrent() - m_setup_pool[i].created_time > 1800);
         bool still_valid = IsSetupStillValidForEntry(m_setup_pool[i], features);

         if(time_out || !still_valid)
         {
            m_setup_pool[i].state                  = STATE_REJECTED;
            m_setup_pool[i].last_state_change_time = TimeCurrent();
            m_setup_pool[i].last_event             = EXEC_EVENT_REJECTED;
            m_setup_pool[i].log_msg                = time_out ?
                                                     "انقضای ۳۰ دقیقه اعتبار PENDING" :
                                                     "ریجکت PENDING: شرایط ورود معتبر نیست.";

            if(TimeCurrent() - last_monitor_log >= MONITOR_LOG_INTERVAL)
            {
               last_monitor_log = TimeCurrent();
               Print("❌ [UNIT4] ستاپ PENDING ریجکت شد. ID=", m_setup_pool[i].setup_id);
            }

            LogSetupToCSV(m_setup_pool[i]);
            continue;
         }
      }

      // ---------------------------------------------------------
      // لایه ۲: مدیریت ستاپ‌های ACTIVE
      // ---------------------------------------------------------
      if(m_setup_pool[i].state == STATE_ACTIVE)
      {
         if(m_setup_pool[i].trade_type == ORDER_TYPE_BUY)
         {
            double target_space = m_setup_pool[i].tp - m_setup_pool[i].entry_price;

            if(target_space > 0.0 &&
               current_price >= m_setup_pool[i].entry_price + target_space * 0.5 &&
               m_setup_pool[i].sl < m_setup_pool[i].entry_price)
            {
               m_setup_pool[i].sl                     = m_setup_pool[i].entry_price;
               m_setup_pool[i].break_even_applied     = true;
               m_setup_pool[i].last_management_action = MANAGE_BREAK_EVEN;
               m_setup_pool[i].management_count++;
               m_setup_pool[i].last_event             = EXEC_EVENT_MANAGED;
               m_setup_pool[i].log_msg                = "ریسک‌فری شد.";

               if(TimeCurrent() - last_monitor_log >= MONITOR_LOG_INTERVAL)
               {
                  last_monitor_log = TimeCurrent();
                  Print("🛡️ [UNIT4] BE فعال شد. ID=", m_setup_pool[i].setup_id);
               }

               LogSetupToCSV(m_setup_pool[i]);
            }
         }
         else if(m_setup_pool[i].trade_type == ORDER_TYPE_SELL)
         {
            double target_space = m_setup_pool[i].entry_price - m_setup_pool[i].tp;

            if(target_space > 0.0 &&
               current_price <= m_setup_pool[i].entry_price - target_space * 0.5 &&
               m_setup_pool[i].sl > m_setup_pool[i].entry_price)
            {
               m_setup_pool[i].sl                     = m_setup_pool[i].entry_price;
               m_setup_pool[i].break_even_applied     = true;
               m_setup_pool[i].last_management_action = MANAGE_BREAK_EVEN;
               m_setup_pool[i].management_count++;
               m_setup_pool[i].last_event             = EXEC_EVENT_MANAGED;
               m_setup_pool[i].log_msg                = "ریسک‌فری شد.";

               if(TimeCurrent() - last_monitor_log >= MONITOR_LOG_INTERVAL)
               {
                  last_monitor_log = TimeCurrent();
                  Print("🛡️ [UNIT4] BE فعال شد. ID=", m_setup_pool[i].setup_id);
               }

               LogSetupToCSV(m_setup_pool[i]);
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| واحد ۴: ثبت و آرشیو ستاپ‌ها در سیستم فایل بصورت CSV                 |
//+------------------------------------------------------------------+
void CBrain::LogSetupToCSV(const TradeSetup &setup)
{
   string filename = "Brain_Archive\\Setups_History.csv";
   bool is_new = !FileIsExist(filename, FILE_COMMON);

   int h = FileOpen(filename, FILE_WRITE | FILE_READ | FILE_CSV | FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
   {
      Print("❌ [واحد ۴] خطای باز کردن فایل تاریخچه CSV. کد خطا: ", GetLastError());
      return;
   }

   FileSeek(h, 0, SEEK_END);

   if(is_new)
   {
      FileWrite(h,
                "SetupID","Symbol","SetupMode","TradeType","EntryPrice","SL","TP","State",
                "CreatedTime","LastStateChangeTime","OpenedTime","ClosedTime",
                "OpenedPrice","ClosedPrice",
                "PositionTicket","OrderTicket","DealTicket",
                "RequestedVolume","FilledVolume","ClosedVolume","VolumeModifier",
                "RealizedProfit","Commission","Swap","Fees",
                "CloseReason","LastManagementAction","LastEvent","ManagementCount",
                "BreakEvenApplied","RiskFreeApplied","PartialCloseApplied","PartialCloseCount",
                "SentToExecutor","EarlyExitSent","OpenReported","CloseReported",
                "IsRecovered","IsClosedFinal",
                "ExecutorRetcode","ExecutorRetmsg","ExecutorNote",
                "DayOfWeek","Session","LogMsg");
   }

   FileWrite(h,
             (string)setup.setup_id,
             setup.symbol,
             IntegerToString(setup.setup_mode),
             IntegerToString(setup.trade_type),
             DoubleToString(setup.entry_price, _Digits),
             DoubleToString(setup.sl, _Digits),
             DoubleToString(setup.tp, _Digits),
             IntegerToString(setup.state),
             TimeToString(setup.created_time, TIME_DATE | TIME_SECONDS),
             TimeToString(setup.last_state_change_time, TIME_DATE | TIME_SECONDS),
             (setup.opened_time > 0 ? TimeToString(setup.opened_time, TIME_DATE | TIME_SECONDS) : ""),
             (setup.closed_time > 0 ? TimeToString(setup.closed_time, TIME_DATE | TIME_SECONDS) : ""),
             DoubleToString(setup.opened_price, _Digits),
             DoubleToString(setup.closed_price, _Digits),
             (string)setup.position_ticket,
             (string)setup.order_ticket,
             (string)setup.deal_ticket,
             DoubleToString(setup.requested_volume, 2),
             DoubleToString(setup.filled_volume, 2),
             DoubleToString(setup.closed_volume, 2),
             DoubleToString(setup.volume_modifier, 2),
             DoubleToString(setup.realized_profit, 2),
             DoubleToString(setup.commission, 2),
             DoubleToString(setup.swap, 2),
             DoubleToString(setup.fees, 2),
             IntegerToString(setup.close_reason),
             IntegerToString(setup.last_management_action),
             IntegerToString(setup.last_event),
             IntegerToString(setup.management_count),
             (setup.break_even_applied ? "true" : "false"),
             (setup.risk_free_applied ? "true" : "false"),
             (setup.partial_close_applied ? "true" : "false"),
             IntegerToString(setup.partial_close_count),
             (setup.sent_to_executor ? "true" : "false"),
             (setup.early_exit_sent ? "true" : "false"),
             (setup.open_reported ? "true" : "false"),
             (setup.close_reported ? "true" : "false"),
             (setup.is_recovered ? "true" : "false"),
             (setup.is_closed_final ? "true" : "false"),
             IntegerToString(setup.executor_retcode),
             setup.executor_retmsg,
             setup.executor_note,
             IntegerToString(setup.setup_day_of_week),
             setup.setup_session,
             setup.log_msg);

   FileClose(h);
}

//+------------------------------------------------------------------+
//| موتور محرک خط لوله (Pipeline Execution Flow)                    |
//+------------------------------------------------------------------+
void CBrain::ProcessNextTick(void)
{
   datetime server_time = TimeCurrent();
   MqlDateTime t;
   TimeToStruct(server_time, t);

   int total_symbols = ArraySize(m_watchlist);

   static datetime last_pipeline_log = 0;
   bool print_tick_status = (TimeCurrent() - last_pipeline_log >= 60);
   if(print_tick_status)
   {
      Print("🔄 [واحد ۴ - پایپ‌لاین] شروع چرخه پایش موازی. تعداد کل نمادهای واچ‌لیست در فایل: ", total_symbols);
      last_pipeline_log = TimeCurrent();
   }

   for(int i = 0; i < total_symbols; i++)
   {
      if(server_time - m_symbol_last_processed[i] < UNIT4_SYMBOL_THROTTLE_SEC)
         continue;

//---------------------------------------------------------------      
      SymbolPackage    raw_package;
      
      
      
      
//---------------------------------------------------------------      
      FeaturesPayload  features;
      

//---------------------------------------------------------------
      StrategyDecision decision;

      FetchAndCache(m_watchlist[i], raw_package);
      TapUnit1(raw_package);
      
      ExtractFeatures(raw_package, features);
      TapUnit2(features);
      if(m_strategy_core != NULL)
         (*m_strategy_core).Evaluate(features, decision);

      ProcessSetupGeneration(decision, raw_package);
      MonitorAndEnforceRules(features);
      m_symbol_last_processed[i] = server_time;

      if(decision.decision == DECISION_FORCE_CLOSE)
      {
         for(int k = 0; k < ArraySize(m_setup_pool); k++)
         {
            if(m_setup_pool[k].symbol != m_watchlist[i])
               continue;

            if(m_setup_pool[k].state != STATE_ACTIVE)
               continue;

            if(m_setup_pool[k].is_closed_final || m_setup_pool[k].close_reported)
               continue;

            m_setup_pool[k].state                  = STATE_EARLY_EXIT;
            m_setup_pool[k].last_state_change_time = TimeCurrent();
            m_setup_pool[k].last_event             = EXEC_EVENT_CLOSE_REQUESTED;
            m_setup_pool[k].log_msg                = "دستور صریح خروج اضطراری شبکه عصبی/ماتریسی واحد ۳";
            m_setup_pool[k].early_exit_sent        = false;

            Print("🚨 [واحد ۴ - خط لوله] خروج اضطراری سراسری (FORCE_CLOSE) از واحد ۳ برای نماد ",
                  m_watchlist[i], " روی ستاپ ID: ", m_setup_pool[k].setup_id);

            LogSetupToCSV(m_setup_pool[k]);
         }
      }
   }
}

//====================================================================
//                          UNIT5
//            واحد ۵: نقاط اتصال استاندارد و پورت‌های ارتباطی با اکسپرت (API)
//====================================================================

int CBrain::FetchPendingSetups(TradeSetup &out_list[])
  {
   int count = 0;
   int total = ArraySize(m_setup_pool);
   ArrayResize(out_list, 0);

   for(int i = 0; i < total; i++)
     {
      bool should_send = false;

      // ستاپ جدیدی که هنوز به اکسپرت تحویل نشده
      if(m_setup_pool[i].state == STATE_PENDING && !m_setup_pool[i].sent_to_executor)
         should_send = true;

      // ستاپ فعالی که برای خروج اضطراری علامت خورده ولی هنوز ack ارسال نگرفته
      else if(m_setup_pool[i].state == STATE_EARLY_EXIT && !m_setup_pool[i].early_exit_sent)
         should_send = true;

      if(!should_send)
         continue;

      count++;
      ArrayResize(out_list, count);
      out_list[count - 1] = m_setup_pool[i];

      Print("📦 [UNIT5] Setup queued for executor -> ID=",
            m_setup_pool[i].setup_id,
            " | state=", EnumToString(m_setup_pool[i].state),
            " | sent_to_executor=", m_setup_pool[i].sent_to_executor,
            " | early_exit_sent=", m_setup_pool[i].early_exit_sent);
     }

   return count;
  }
//------------------------------------------------------------------
  int CBrain::FindSetupIndexById(ulong id) const
  {
   for(int i = 0; i < ArraySize(m_setup_pool); i++)
     {
      if(m_setup_pool[i].setup_id == id)
         return i;
     }

   return -1;
  }

//--------------------------------------------------------------------------
void CBrain::SyncSetupState(ulong id, ENUM_SETUP_STATE new_state)
  {
   TradeExecutionReport report;
   ResetTradeExecutionReport(report);

   report.setup_id   = id;
   report.state      = new_state;
   report.source     = REPORT_SOURCE_EXECUTOR;
   report.event_time = TimeCurrent();

   switch(new_state)
     {
      case STATE_ACTIVE:
         report.event_type = EXEC_EVENT_ORDER_OPENED;
         report.note       = "State-only sync: setup activated by executor.";
         break;

      case STATE_EARLY_EXIT:
         report.event_type = EXEC_EVENT_CLOSE_REQUESTED;
         report.note       = "State-only sync: early exit requested.";
         break;

      case STATE_CLOSED:
         report.event_type = EXEC_EVENT_ORDER_CLOSED;
         report.note       = "State-only sync: position closed.";
         report.is_final_close = true;
         break;

      case STATE_REJECTED:
         report.event_type = EXEC_EVENT_REJECTED;
         report.note       = "State-only sync: setup rejected.";
         break;

      case STATE_FAILED:
         report.event_type = EXEC_EVENT_FAILED;
         report.note       = "State-only sync: execution failed.";
         break;

      case STATE_PENDING:
      case STATE_QUEUED:
      case STATE_NONE:
      default:
         report.event_type = EXEC_EVENT_NONE;
         report.note       = "State-only sync.";
         break;
     }

   SyncSetupReport(report);
  }
//-----------------------------------------------------------------------
void CBrain::ApplyExecutionReportToSetup(TradeSetup &setup, const TradeExecutionReport &report)
  {
   datetime effective_time = (report.event_time > 0 ? report.event_time : TimeCurrent());

   // snapshot قبل از تغییرات برای جلوگیری از inflate شدن شمارنده‌ها
   ENUM_EXECUTION_EVENT   prev_event             = setup.last_event;
   ENUM_MANAGEMENT_ACTION prev_management_action = setup.last_management_action;
   ulong                  prev_deal_ticket       = setup.deal_ticket;

   //==============================
   // state / transition tracking
   //==============================
   if(report.state != STATE_NONE)
     {
      if(report.state != setup.state)
        {
         setup.state = report.state;
         setup.last_state_change_time = effective_time;
        }
     }

   if(report.event_type != EXEC_EVENT_NONE)
      setup.last_event = report.event_type;

   //==============================
   // tickets
   //==============================
   if(report.position_ticket > 0)
      setup.position_ticket = report.position_ticket;

   if(report.order_ticket > 0)
      setup.order_ticket = report.order_ticket;

   if(report.deal_ticket > 0)
      setup.deal_ticket = report.deal_ticket;

   //==============================
   // prices and levels
   //==============================
   if(report.entry_price > 0.0)
      setup.entry_price = report.entry_price;

   if(report.sl > 0.0)
      setup.sl = report.sl;

   if(report.tp > 0.0)
      setup.tp = report.tp;

   if(report.opened_price > 0.0)
      setup.opened_price = report.opened_price;

   if(report.closed_price > 0.0)
      setup.closed_price = report.closed_price;

   //==============================
   // timing
   //==============================
   if(report.opened_time > 0)
      setup.opened_time = report.opened_time;

   if(report.closed_time > 0)
      setup.closed_time = report.closed_time;

   //==============================
   // volume
   //==============================
   if(report.requested_volume > 0.0)
      setup.requested_volume = report.requested_volume;

   if(report.filled_volume > 0.0)
      setup.filled_volume = report.filled_volume;

   if(report.closed_volume > 0.0)
      setup.closed_volume = report.closed_volume;

   //==============================
   // outcome
   //==============================
   if(report.close_reason != CLOSE_REASON_NONE)
      setup.close_reason = report.close_reason;

   //==============================
   // control flags
   //==============================
   if(report.event_type == EXEC_EVENT_SENT_TO_EXECUTOR)
      setup.sent_to_executor = true;

   if(report.event_type == EXEC_EVENT_CLOSE_REQUESTED)
      setup.early_exit_sent = true;

   if(report.event_type == EXEC_EVENT_ORDER_OPENED)
      setup.open_reported = true;

   if(report.source == REPORT_SOURCE_RECOVERY)
      setup.is_recovered = true;

   //==============================
   // management
   //==============================
   if(report.management_action != MANAGE_NONE)
     {
      bool new_management_event = true;

      // اگر همان event/action قبلی دوباره sync شده، شمارنده را دوباره زیاد نکن
      if(prev_event == report.event_type &&
         prev_management_action == report.management_action)
        {
         // اگر deal جدید نداریم، به احتمال زیاد replay همان گزارش است
         if(report.deal_ticket == 0 || report.deal_ticket == prev_deal_ticket)
            new_management_event = false;
        }

      setup.last_management_action = report.management_action;

      if(new_management_event)
         setup.management_count++;

      if(report.management_action == MANAGE_BREAK_EVEN)
         setup.break_even_applied = true;

      if(report.management_action == MANAGE_RISK_FREE)
         setup.risk_free_applied = true;

      if(report.management_action == MANAGE_PARTIAL_CLOSE)
        {
         setup.partial_close_applied = true;

         if(new_management_event)
            setup.partial_close_count++;
        }
     }

   // اگر report صراحتاً partial-close را اعلام کرده ولی action نیاورده
   if(report.is_partial_close)
      setup.partial_close_applied = true;

   //==============================
   // final close only
   //==============================
   bool is_final_close_report =
      report.is_final_close ||
      report.state == STATE_CLOSED ||
      (report.event_type == EXEC_EVENT_ORDER_CLOSED && !report.is_partial_close);

   if(is_final_close_report)
     {
      setup.realized_profit = report.realized_profit;
      setup.commission      = report.commission;
      setup.swap            = report.swap;
      setup.fees            = report.fees;

      if(report.closed_price > 0.0)
         setup.closed_price = report.closed_price;

      if(report.closed_time > 0)
         setup.closed_time = report.closed_time;

      setup.close_reported  = true;
      setup.is_closed_final = true;
     }

   //==============================
   // diagnostics
   //==============================
   setup.executor_retcode = report.executor_retcode;

   if(report.executor_retmsg != "")
      setup.executor_retmsg = report.executor_retmsg;

   if(report.note != "")
     {
      setup.executor_note = report.note;
      setup.log_msg       = report.note;
     }
  }

void CBrain::SyncSetupReport(const TradeExecutionReport &report)
  {
   int idx = FindSetupIndexById(report.setup_id);
   if(idx < 0)
     {
      Print("WARNING: SyncSetupReport could not find setup_id=", report.setup_id);
      return;
     }

   ApplyExecutionReportToSetup(m_setup_pool[idx], report);

   // normalize semantic close state
   if(m_setup_pool[idx].state == STATE_CLOSED &&
      m_setup_pool[idx].close_reason == CLOSE_REASON_NONE)
     {
      m_setup_pool[idx].close_reason = CLOSE_REASON_UNKNOWN;
     }

   // fallback log message if note was not provided
   if(m_setup_pool[idx].log_msg == "")
     {
      switch(m_setup_pool[idx].last_event)
        {
         case EXEC_EVENT_ORDER_OPENED:
            m_setup_pool[idx].log_msg = "اکسپرت معامله را با موفقیت باز کرد.";
            break;

         case EXEC_EVENT_MANAGED:
            m_setup_pool[idx].log_msg = "اکسپرت یک عملیات مدیریت پوزیشن را ثبت کرد.";
            break;

         case EXEC_EVENT_CLOSE_REQUESTED:
            m_setup_pool[idx].log_msg = "درخواست خروج برای اکسپرت ثبت شد.";
            break;

         case EXEC_EVENT_ORDER_CLOSED:
            m_setup_pool[idx].log_msg = "اکسپرت بسته شدن نهایی معامله را گزارش کرد.";
            break;

         case EXEC_EVENT_REJECTED:
            m_setup_pool[idx].log_msg = "ستاپ پیش از اجرا رد شد.";
            break;

         case EXEC_EVENT_FAILED:
            m_setup_pool[idx].log_msg = "اجرای ستاپ با خطا مواجه شد.";
            break;

         default:
            m_setup_pool[idx].log_msg = "گزارش اجرایی برای ستاپ ثبت شد.";
            break;
        }
     }

   LogSetupToCSV(m_setup_pool[idx]);
  }
