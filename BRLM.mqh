//+------------------------------------------------------------------+
//| Brain Research & Learning Module (BRLM)                         |
//| مستقل و self-contained                                           |
//+------------------------------------------------------------------+
// #pragma once

//----------------------
// 0) Self-contained fallbacks
//----------------------
#define BRLM_TF_COUNT 8

enum BRLM_SetupState
{
   SETUP_REJECT = 0,
   SETUP_TP     = 1,
   SETUP_SL     = -1
};


struct BRE_SymbolRelation
{
   string symbol_a;
   string symbol_b;
   string corr_direction;
   double corr_R;
   double anti_corr_score;
   double session_overlap;
   double regime_overlap;
};

//----------------------
// 0.5) Passive tap declarations
//----------------------
// Forward declarations for types defined in Brain.mqh
struct FeaturesPayload;
struct TradeSetup;
struct Bucket6Entry;

void BRLM_TapUnit1(const string symbol,
                   const int total_candles_per_tf,
                   const bool tf0,
                   const bool tf1,
                   const bool tf2,
                   const bool tf3,
                   const bool tf4,
                   const bool tf5,
                   const bool tf6,
                   const bool tf7);

void BRLM_TapUnit2(const FeaturesPayload &f);
void BRLM_TapUnit3(const TradeSetup &s);
void BRLM_TapUnit4(const TradeSetup &s);
void BRLM_TapUnit6(const string symbol, const Bucket6Entry &e);


//----------------------
// 1) ساختارهای داده
//----------------------
struct NotebookRecord
{
   string   decision_id;
   datetime timestamp;
   string   symbol;
   int      day_of_week;
   int      session;
   double   swing_conviction;
   double   scalp_conviction;
   int      decision;
   double   retail_emotional_index;
   double   institutional_activity;
   int      market_regime;
   string   summary;
};

struct SetupResult
{
   string   decision_id;
   string   symbol;
   datetime created_time;
   datetime closed_time;
   int      state;
   double   entry_price;
   double   exit_price;
   double   r_value;
   int      session;
   int      day_of_week;
};

struct BrainWeights
{
   double swing_weight;
   double scalp_weight;
   double regime_weight[3];
   double emotion_weight;
   double institution_weight;
   double session_weight[4];
   double day_weight[7];
};

//----------------------
// 1.5) Passive Access Patch
//----------------------
bool g_brlm_unit1_tap_enabled = true;
bool g_brlm_unit2_tap_enabled = true;
bool g_brlm_unit3_tap_enabled = true;
bool g_brlm_unit4_tap_enabled = true;
bool g_brlm_unit6_tap_enabled = true;

//----------------------
// 2) Helpers
//----------------------
string BRLM_WeightsFile()
{
   return "Brain_Archive\\BrainWeights.csv";
}

string BRLM_Unit1TapFile()
{
   return "Brain_Archive\\BRLM_Unit1_Tap.csv";
}

string BRLM_Unit2TapFile()
{
   return "Brain_Archive\\BRLM_Unit2_Tap.csv";
}

int BRLM_ClampIndex(const int value,const int min_value,const int max_value)
{
   if(value < min_value) return min_value;
   if(value > max_value) return max_value;
   return value;
}

double BRLM_ClampWeight(const double value)
{
   return MathMax(0.1, MathMin(value, 3.0));
}

void BRLM_InitDefaultWeights(BrainWeights &w)
{
   w.swing_weight       = 1.0;
   w.scalp_weight       = 1.0;
   w.emotion_weight     = 1.0;
   w.institution_weight = 1.0;

   for(int i=0; i<3; i++)
      w.regime_weight[i] = 1.0;

   for(int i=0; i<4; i++)
      w.session_weight[i] = 1.0;

   for(int i=0; i<7; i++)
      w.day_weight[i] = 1.0;
}

void BRLM_NormalizeWeights(BrainWeights &w)
{
   w.swing_weight       = BRLM_ClampWeight(w.swing_weight);
   w.scalp_weight       = BRLM_ClampWeight(w.scalp_weight);
   w.emotion_weight     = BRLM_ClampWeight(w.emotion_weight);
   w.institution_weight = BRLM_ClampWeight(w.institution_weight);

   for(int i=0; i<3; i++)
      w.regime_weight[i] = BRLM_ClampWeight(w.regime_weight[i]);

   for(int i=0; i<4; i++)
      w.session_weight[i] = BRLM_ClampWeight(w.session_weight[i]);

   for(int i=0; i<7; i++)
      w.day_weight[i] = BRLM_ClampWeight(w.day_weight[i]);
}

//----------------------
// 3) اینترفیس حافظه
//----------------------
bool LoadNotebook(NotebookRecord &out_records[])
{
   string filename = "Brain_Archive\\Notebook.csv";

   if(!FileIsExist(filename, FILE_COMMON))
      return false;

   int h = FileOpen(filename, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return false;

   FileReadString(h);
   ArrayResize(out_records, 0);

   while(!FileIsEnding(h))
   {
      NotebookRecord r;

      r.decision_id            = FileReadString(h);
      r.timestamp              = StringToTime(FileReadString(h));
      r.symbol                 = FileReadString(h);
      r.day_of_week            = (int)FileReadNumber(h);
      r.session                = (int)FileReadNumber(h);
      r.swing_conviction       = FileReadNumber(h);
      r.scalp_conviction       = FileReadNumber(h);
      r.decision               = (int)FileReadNumber(h);
      r.retail_emotional_index = FileReadNumber(h);
      r.institutional_activity = FileReadNumber(h);
      r.market_regime          = (int)FileReadNumber(h);
      r.summary                = FileReadString(h);

      if(r.decision_id == "" && r.symbol == "" && FileIsEnding(h))
         break;

      int sz = ArraySize(out_records);
      ArrayResize(out_records, sz + 1);
      out_records[sz] = r;
   }

   FileClose(h);
   return true;
}

bool LoadSetupHistory(SetupResult &out_results[])
{
   string filename = "Brain_Archive\\Setups_History.csv";

   if(!FileIsExist(filename, FILE_COMMON))
      return false;

   int h = FileOpen(filename, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return false;

   FileReadString(h);
   ArrayResize(out_results, 0);

   while(!FileIsEnding(h))
   {
      SetupResult r;

      r.decision_id  = FileReadString(h);
      r.symbol       = FileReadString(h);
      r.created_time = StringToTime(FileReadString(h));
      r.closed_time  = StringToTime(FileReadString(h));
      r.state        = (int)FileReadNumber(h);
      r.entry_price  = FileReadNumber(h);
      r.exit_price   = FileReadNumber(h);
      r.r_value      = FileReadNumber(h);
      r.session      = (int)FileReadNumber(h);
      r.day_of_week  = (int)FileReadNumber(h);

      if(r.decision_id == "" && r.symbol == "" && FileIsEnding(h))
         break;

      int sz = ArraySize(out_results);
      ArrayResize(out_results, sz + 1);
      out_results[sz] = r;
   }

   FileClose(h);
   return true;
}

//----------------------
// 4) موتور وزن‌ها
//----------------------
bool LoadBrainWeights(BrainWeights &w)
{
   BRLM_InitDefaultWeights(w);

   string filename = BRLM_WeightsFile();
   if(!FileIsExist(filename, FILE_COMMON))
      return false;

   int h = FileOpen(filename, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return false;

   string key = "";
   while(!FileIsEnding(h))
   {
      key = FileReadString(h);
      if(key == "")
         break;

      if(key == "swing_weight")             w.swing_weight = FileReadNumber(h);
      else if(key == "scalp_weight")        w.scalp_weight = FileReadNumber(h);
      else if(key == "emotion_weight")      w.emotion_weight = FileReadNumber(h);
      else if(key == "institution_weight")  w.institution_weight = FileReadNumber(h);
      else if(key == "regime_0")            w.regime_weight[0] = FileReadNumber(h);
      else if(key == "regime_1")            w.regime_weight[1] = FileReadNumber(h);
      else if(key == "regime_2")            w.regime_weight[2] = FileReadNumber(h);
      else if(key == "session_0")           w.session_weight[0] = FileReadNumber(h);
      else if(key == "session_1")           w.session_weight[1] = FileReadNumber(h);
      else if(key == "session_2")           w.session_weight[2] = FileReadNumber(h);
      else if(key == "session_3")           w.session_weight[3] = FileReadNumber(h);
      else if(key == "day_0")               w.day_weight[0] = FileReadNumber(h);
      else if(key == "day_1")               w.day_weight[1] = FileReadNumber(h);
      else if(key == "day_2")               w.day_weight[2] = FileReadNumber(h);
      else if(key == "day_3")               w.day_weight[3] = FileReadNumber(h);
      else if(key == "day_4")               w.day_weight[4] = FileReadNumber(h);
      else if(key == "day_5")               w.day_weight[5] = FileReadNumber(h);
      else if(key == "day_6")               w.day_weight[6] = FileReadNumber(h);
      else                                  FileReadString(h);
   }

   FileClose(h);
   BRLM_NormalizeWeights(w);
   return true;
}

void SaveBrainWeights(const BrainWeights &w)
{
   string filename = BRLM_WeightsFile();
   int h = FileOpen(filename, FILE_WRITE|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
   {
      Print("[BRLM] Cannot save brain weights.");
      return;
   }

   FileWrite(h, "swing_weight",       w.swing_weight);
   FileWrite(h, "scalp_weight",       w.scalp_weight);
   FileWrite(h, "emotion_weight",     w.emotion_weight);
   FileWrite(h, "institution_weight", w.institution_weight);

   for(int i=0; i<3; i++)
      FileWrite(h, "regime_" + IntegerToString(i), w.regime_weight[i]);

   for(int i=0; i<4; i++)
      FileWrite(h, "session_" + IntegerToString(i), w.session_weight[i]);

   for(int i=0; i<7; i++)
      FileWrite(h, "day_" + IntegerToString(i), w.day_weight[i]);

   FileClose(h);
}

void UpdateStrategyWeights(const NotebookRecord &rec,const SetupResult &res)
{
   BrainWeights w;
   LoadBrainWeights(w);

   int regime_idx = BRLM_ClampIndex(rec.market_regime, 0, 2);
   int session_idx = BRLM_ClampIndex(rec.session, 0, 3);
   int day_idx = BRLM_ClampIndex(rec.day_of_week - 1, 0, 6);

   double alpha = 0.01;
   double beta  = 0.015;
   double gamma = 0.02;
   double delta = 0.01;
   double k_session = 0.005;
   double k_day     = 0.005;

   if(res.state == SETUP_TP)
   {
      w.swing_weight += alpha * rec.swing_conviction;
      w.scalp_weight += beta  * rec.scalp_conviction;
      w.regime_weight[regime_idx] += gamma;
      w.institution_weight += delta * rec.institutional_activity;
      w.session_weight[session_idx] += k_session;
      w.day_weight[day_idx] += k_day;
   }
   else if(res.state == SETUP_SL)
   {
      w.swing_weight -= alpha * rec.swing_conviction;
      w.scalp_weight -= beta  * rec.scalp_conviction;
      w.regime_weight[regime_idx] -= gamma;
      w.emotion_weight -= delta * rec.retail_emotional_index;
      w.session_weight[session_idx] -= k_session;
      w.day_weight[day_idx] -= k_day;
   }
   else if(res.state == SETUP_REJECT)
   {
      w.session_weight[session_idx] -= k_session;
      w.day_weight[day_idx] -= k_day;
   }

   if(res.r_value > 2.0)
   {
      w.swing_weight += 0.02;
      w.scalp_weight += 0.02;
   }
   else if(res.r_value < -1.0)
   {
      w.swing_weight -= 0.02;
      w.scalp_weight -= 0.02;
   }

   BRLM_NormalizeWeights(w);
   SaveBrainWeights(w);

   Print("[BRLM] Weights updated.");
}


//----------------------
// 5) موتور یادگیری
//----------------------
void LearnFromHistory()
{
   NotebookRecord notebook[];
   SetupResult setups[];

   if(!LoadNotebook(notebook))
      return;
   if(!LoadSetupHistory(setups))
      return;

   for(int i=0; i<ArraySize(notebook); i++)
   {
      string id = notebook[i].decision_id;

      for(int j=0; j<ArraySize(setups); j++)
      {
         if(setups[j].decision_id == id)
         {
            UpdateStrategyWeights(notebook[i], setups[j]);
            break;
         }
      }
   }

   Print("[BRLM] Learning cycle completed.");
}

//----------------------
// 6) Orchestrator
//----------------------
void BRE_RunSessionResearch();
void BRE_RunDayResearch();
void BRE_RunSymbolRelationsResearch();
void BRE_RunBehaviorShiftResearch();
void BRE_RunWeightScenarioBacktest();
void BRE_SelectBestScenario();
void BRE_RunHarmonyDetector();

void BRLM_DailyLearningCycle()
{
   Print("[BRLM] Daily learning cycle started...");
   LearnFromHistory();
   Print("[BRLM] Daily learning cycle finished.");
}

void BRLM_MonthlyResearchCycle()
{
   Print("[BRLM] Monthly research cycle started...");
   BRE_RunSessionResearch();
   BRE_RunDayResearch();
   BRE_RunSymbolRelationsResearch();
   BRE_RunBehaviorShiftResearch();
   BRE_RunWeightScenarioBacktest();
   BRE_RunHarmonyDetector();
   Print("[BRLM] Monthly research cycle finished.");
}

//----------------------
// 7) Passive Tap Implementations
//----------------------
void BRLM_TapUnit1(const string symbol,
                   const int total_candles_per_tf,
                   const bool tf0,
                   const bool tf1,
                   const bool tf2,
                   const bool tf3,
                   const bool tf4,
                   const bool tf5,
                   const bool tf6,
                   const bool tf7)
{
   if(!g_brlm_unit1_tap_enabled)
      return;

   string filename = BRLM_Unit1TapFile();
   bool exists = FileIsExist(filename, FILE_COMMON);

   int h = FileOpen(filename, FILE_READ|FILE_WRITE|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
   {
      Print("[BRLM] Unit1 tap open failed.");
      return;
   }

   if(!exists || FileSize(h) == 0)
   {
      FileWrite(h,
                "timestamp",
                "symbol",
                "total_candles_per_tf",
                "tf0",
                "tf1",
                "tf2",
                "tf3",
                "tf4",
                "tf5",
                "tf6",
                "tf7");
   }
   else
   {
      FileSeek(h, 0, SEEK_END);
   }

   FileWrite(h,
             TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS),
             symbol,
             total_candles_per_tf,
             (int)tf0,
             (int)tf1,
             (int)tf2,
             (int)tf3,
             (int)tf4,
             (int)tf5,
             (int)tf6,
             (int)tf7);

   FileClose(h);
}

void BRLM_TapUnit2(const FeaturesPayload &f);

//----------------------
// 8) BRE Loaders
//----------------------
bool BRE_LoadSessionProfile(double &avgR[], double &win[], double &dd[])
{
   ArrayResize(avgR, 4);
   ArrayResize(win, 4);
   ArrayResize(dd, 4);

   for(int i=0; i<4; i++)
   {
      avgR[i] = 0.0;
      win[i]  = 0.0;
      dd[i]   = 0.0;
   }

   string filename = "Brain_Archive\\BRE_SessionProfile.csv";
   if(!FileIsExist(filename, FILE_COMMON))
      return false;

   int h = FileOpen(filename, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return false;

   FileReadString(h);

   while(!FileIsEnding(h))
   {
      int session = (int)FileReadNumber(h);
      int count   = (int)FileReadNumber(h);
      double wr   = FileReadNumber(h);
      double ar   = FileReadNumber(h);
      double adr  = FileReadNumber(h);

      if(session >= 0 && session < 4)
      {
         avgR[session] = ar;
         win[session]  = (count > 0 ? wr : 0.0);
         dd[session]   = adr;
      }
   }

   FileClose(h);
   return true;
}

bool BRE_LoadDayProfile(double &avgR[], double &win[], double &dd[])
{
   ArrayResize(avgR, 7);
   ArrayResize(win, 7);
   ArrayResize(dd, 7);

   for(int i=0; i<7; i++)
   {
      avgR[i] = 0.0;
      win[i]  = 0.0;
      dd[i]   = 0.0;
   }

   string filename = "Brain_Archive\\BRE_DayProfile.csv";
   if(!FileIsExist(filename, FILE_COMMON))
      return false;

   int h = FileOpen(filename, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return false;

   FileReadString(h);

   while(!FileIsEnding(h))
   {
      int day     = (int)FileReadNumber(h);
      int count   = (int)FileReadNumber(h);
      double wr   = FileReadNumber(h);
      double ar   = FileReadNumber(h);
      double adr  = FileReadNumber(h);

      int idx = day - 1;
      if(idx >= 0 && idx < 7)
      {
         avgR[idx] = ar;
         win[idx]  = (count > 0 ? wr : 0.0);
         dd[idx]   = adr;
      }
   }

   FileClose(h);
   return true;
}

int BRE_LoadBehaviorShift(int &years[], double &behavior_index[])
{
   ArrayResize(years, 0);
   ArrayResize(behavior_index, 0);

   string filename = "Brain_Archive\\BRE_BehaviorShift.csv";
   if(!FileIsExist(filename, FILE_COMMON))
      return 0;

   int h = FileOpen(filename, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return 0;

   FileReadString(h);

   while(!FileIsEnding(h))
   {
      int year = (int)FileReadNumber(h);
      FileReadNumber(h);
      FileReadNumber(h);
      FileReadNumber(h);
      FileReadNumber(h);
      double behavior = FileReadNumber(h);

      int sz = ArraySize(years);
      ArrayResize(years, sz + 1);
      ArrayResize(behavior_index, sz + 1);
      years[sz] = year;
      behavior_index[sz] = behavior;
   }

   FileClose(h);
   return ArraySize(years);
}

bool BRE_LoadSymbolRelations(BRE_SymbolRelation &rel[])
{
   ArrayResize(rel, 0);

   string filename = "Brain_Archive\\BRE_SymbolRelations.csv";
   if(!FileIsExist(filename, FILE_COMMON))
      return false;

   int h = FileOpen(filename, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return false;

   FileReadString(h);

   while(!FileIsEnding(h))
   {
      BRE_SymbolRelation r;
      r.symbol_a         = FileReadString(h);
      r.symbol_b         = FileReadString(h);
      r.corr_R           = FileReadNumber(h);
      r.corr_direction   = FileReadString(h);
      r.anti_corr_score  = FileReadNumber(h);
      r.session_overlap  = FileReadNumber(h);
      r.regime_overlap   = FileReadNumber(h);

      if(r.symbol_a == "" && r.symbol_b == "" && FileIsEnding(h))
         break;

      int sz = ArraySize(rel);
      ArrayResize(rel, sz + 1);
      rel[sz] = r;
   }

   FileClose(h);
   return true;
}

bool BRE_LoadHarmony(int &current_year, int &closest_year, double &score)
{
   current_year = 0;
   closest_year = 0;
   score = 0.0;

   string filename = "Brain_Archive\\BRE_HarmonyDetected.csv";
   if(!FileIsExist(filename, FILE_COMMON))
      return false;

   int h = FileOpen(filename, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return false;

   FileReadString(h);
   current_year = (int)FileReadNumber(h);
   closest_year = (int)FileReadNumber(h);
   score        = FileReadNumber(h);

   FileClose(h);
   return true;
}

void BRE_SelectBestScenario()
{
   string filename = "Brain_Archive\\BRE_WeightScenarios.csv";
   if(!FileIsExist(filename, FILE_COMMON))
      return;

   int h = FileOpen(filename, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return;

   FileReadString(h);

   double best_score = -1e18;
   BrainWeights best;
   BRLM_InitDefaultWeights(best);

   while(!FileIsEnding(h))
   {
      int scenario_id = (int)FileReadNumber(h);

      BrainWeights w;
      w.swing_weight       = FileReadNumber(h);
      w.scalp_weight       = FileReadNumber(h);
      w.regime_weight[0]   = FileReadNumber(h);
      w.regime_weight[1]   = FileReadNumber(h);
      w.regime_weight[2]   = FileReadNumber(h);
      w.emotion_weight     = FileReadNumber(h);
      w.institution_weight = FileReadNumber(h);
      w.session_weight[0]  = FileReadNumber(h);
      w.session_weight[1]  = FileReadNumber(h);
      w.session_weight[2]  = FileReadNumber(h);
      w.session_weight[3]  = FileReadNumber(h);
      w.day_weight[0]      = FileReadNumber(h);
      w.day_weight[1]      = FileReadNumber(h);
      w.day_weight[2]      = FileReadNumber(h);
      w.day_weight[3]      = FileReadNumber(h);
      w.day_weight[4]      = FileReadNumber(h);
      w.day_weight[5]      = FileReadNumber(h);
      w.day_weight[6]      = FileReadNumber(h);

      double total_R       = FileReadNumber(h);
      double max_dd        = FileReadNumber(h);
      double stability     = FileReadNumber(h);
      double harmony       = FileReadNumber(h);

      double score = stability * 0.7 + harmony * 0.3 + total_R * 0.05 - max_dd * 0.02;
      if(score > best_score || scenario_id == 0)
      {
         best_score = score;
         best = w;
      }
   }

   FileClose(h);
   BRLM_NormalizeWeights(best);
   SaveBrainWeights(best);
   Print("[BRE] Best scenario selected and saved.");
}

//----------------------
// 9) BRE Engines
//----------------------
void BRE_RunSessionResearch()
{
   Print("[BRE] Session Research started...");

   SetupResult setups[];
   if(!LoadSetupHistory(setups))
   {
      Print("[BRE] No setup history found.");
      return;
   }

   double total_R[4]     = {0,0,0,0};
   int total_count[4]    = {0,0,0,0};
   int win_count[4]      = {0,0,0,0};
   double total_dd[4]    = {0,0,0,0};

   for(int i=0; i<ArraySize(setups); i++)
   {
      int s = setups[i].session;
      if(s < 0 || s > 3)
         continue;

      total_R[s] += setups[i].r_value;
      total_count[s]++;

      if(setups[i].r_value > 0)
         win_count[s]++;

      if(setups[i].r_value < 0)
         total_dd[s] += MathAbs(setups[i].r_value);
   }

   string filename = "Brain_Archive\\BRE_SessionProfile.csv";
   int h = FileOpen(filename, FILE_WRITE|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
   {
      Print("[BRE] Cannot write session profile.");
      return;
   }

   FileWrite(h,"session","count","win_rate","avg_R","avg_drawdown");

   for(int s=0; s<4; s++)
   {
      if(total_count[s] == 0)
      {
         FileWrite(h, s, 0, 0.0, 0.0, 0.0);
         continue;
      }

      FileWrite(h,
         s,
         total_count[s],
         (double)win_count[s] / total_count[s],
         total_R[s] / total_count[s],
         total_dd[s] / total_count[s]
      );
   }

   FileClose(h);
   Print("[BRE] Session Research completed.");
}

void BRE_RunDayResearch()
{
   Print("[BRE] Day-of-Week Research started...");

   SetupResult setups[];
   if(!LoadSetupHistory(setups))
   {
      Print("[BRE] No setup history found.");
      return;
   }

   double total_R[8]   = {0};
   int total_count[8]  = {0};
   int win_count[8]    = {0};
   double total_dd[8]  = {0};

   for(int i=0; i<ArraySize(setups); i++)
   {
      int d = setups[i].day_of_week;
      if(d < 1 || d > 7)
         continue;

      total_R[d] += setups[i].r_value;
      total_count[d]++;

      if(setups[i].r_value > 0)
         win_count[d]++;

      if(setups[i].r_value < 0)
         total_dd[d] += MathAbs(setups[i].r_value);
   }

   string filename = "Brain_Archive\\BRE_DayProfile.csv";
   int h = FileOpen(filename, FILE_WRITE|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
   {
      Print("[BRE] Cannot write day profile.");
      return;
   }

   FileWrite(h,"day_of_week","count","win_rate","avg_R","avg_drawdown");

   for(int d=1; d<=7; d++)
   {
      if(total_count[d] == 0)
      {
         FileWrite(h, d, 0, 0.0, 0.0, 0.0);
         continue;
      }

      FileWrite(h,
         d,
         total_count[d],
         (double)win_count[d] / total_count[d],
         total_R[d] / total_count[d],
         total_dd[d] / total_count[d]
      );
   }

   FileClose(h);
   Print("[BRE] Day-of-Week Research completed.");
}

void BRE_RunSymbolRelationsResearch()
{
   
   Print("[BRE] Symbol Relations Research started...");

   SetupResult setups[];
   if(!LoadSetupHistory(setups))
   {
      Print("[BRE] No setup history found.");
      return;
   }

   string bre_symbols[];

   for(int i=0; i<ArraySize(setups); i++)
   {
      string sym = setups[i].symbol;
      bool exists = false;

      for(int j=0; j<ArraySize(bre_symbols); j++)
      {
         if(bre_symbols[j] == sym)
         {
            exists = true;
            break;
         }
      }

      if(!exists)
      {
         int sz = ArraySize(bre_symbols);
         ArrayResize(bre_symbols, sz + 1);
         bre_symbols[sz] = sym;
      }
   }

   if(ArraySize(bre_symbols) < 2)
   {
      Print("[BRE] Not enough symbols for correlation.");
      return;
   }

   string filename = "Brain_Archive\\BRE_SymbolRelations.csv";
   int h = FileOpen(filename, FILE_WRITE|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
   {
      Print("[BRE] Cannot write symbol relations.");
      return;
   }

   FileWrite(h,"symbol_a","symbol_b","corr_R","corr_direction","anti_corr_score","session_overlap","regime_overlap");

   for(int a=0; a<ArraySize(bre_symbols); a++)
   {
      for(int b=a+1; b<ArraySize(bre_symbols); b++)
      {
         string symA = bre_symbols[a];
         string symB = bre_symbols[b];

         double RA[], RB[];
         int sessionA[], sessionB[];
         int regimeA[], regimeB[];

         for(int i=0; i<ArraySize(setups); i++)
         {
            if(setups[i].symbol == symA)
            {
               int szA = ArraySize(RA);
               ArrayResize(RA, szA + 1);
               ArrayResize(sessionA, szA + 1);
               ArrayResize(regimeA, szA + 1);

               RA[szA] = setups[i].r_value;
               sessionA[szA] = setups[i].session;
               regimeA[szA] = setups[i].day_of_week;
            }
            else if(setups[i].symbol == symB)
            {
               int szB = ArraySize(RB);
               ArrayResize(RB, szB + 1);
               ArrayResize(sessionB, szB + 1);
               ArrayResize(regimeB, szB + 1);

               RB[szB] = setups[i].r_value;
               sessionB[szB] = setups[i].session;
               regimeB[szB] = setups[i].day_of_week;
            }
         }

         int n = MathMin(ArraySize(RA), ArraySize(RB));
         if(n < 5)
         {
            FileWrite(h, symA, symB, 0.0, "NONE", 0.0, 0.0, 0.0);
            continue;
         }

         double meanA = 0.0, meanB = 0.0;
         for(int i=0; i<n; i++)
         {
            meanA += RA[i];
            meanB += RB[i];
         }
         meanA /= n;
         meanB /= n;

         double num = 0.0, denA = 0.0, denB = 0.0;
         for(int i=0; i<n; i++)
         {
            double da = RA[i] - meanA;
            double db = RB[i] - meanB;
            num += da * db;
            denA += da * da;
            denB += db * db;
         }

         double corr = 0.0;
         if(denA > 0.0 && denB > 0.0)
            corr = num / MathSqrt(denA * denB);

         string direction = "NEUTRAL";
         if(corr > 0.3) direction = "POSITIVE";
         else if(corr < -0.3) direction = "NEGATIVE";

         double anti_corr = MathAbs(MathMin(0.0, corr));

         double session_overlap = 0.0;
         double regime_overlap = 0.0;
         for(int i=0; i<n; i++)
         {
            if(sessionA[i] == sessionB[i])
               session_overlap++;
            if(regimeA[i] == regimeB[i])
               regime_overlap++;
         }

         session_overlap /= n;
         regime_overlap /= n;

         FileWrite(h, symA, symB, corr, direction, anti_corr, session_overlap, regime_overlap);
      }
   }

   FileClose(h);
   Print("[BRE] Symbol Relations Research completed.");
}

void BRE_RunBehaviorShiftResearch()
{
   Print("[BRE] Behavior Shift Research started...");

   SetupResult setups[];
   if(!LoadSetupHistory(setups) || ArraySize(setups) == 0)
   {
      Print("[BRE] No setup history found.");
      return;
   }

   double stophunt_intensity[20]  = {0};
   double liquidity_void_freq[20] = {0};
   double volatility_regime[20]   = {0};
   double killzone_shift[20]      = {0};
   int count_year[20]             = {0};

   MqlDateTime dt0;
   TimeToStruct(setups[0].created_time, dt0);
   int base_year = dt0.year;

   for(int i=0; i<ArraySize(setups); i++)
   {
      MqlDateTime dt;
      TimeToStruct(setups[i].created_time, dt);
      int y = dt.year - base_year;

      if(y < 0 || y >= 20)
         continue;

      count_year[y]++;

      double R = setups[i].r_value;
      if(R < -1.0)
         stophunt_intensity[y] += MathAbs(R);
      if(R > 2.0)
         liquidity_void_freq[y] += R;

      volatility_regime[y] += MathAbs(setups[i].exit_price - setups[i].entry_price);
      killzone_shift[y] += (double)setups[i].session;
   }

   string filename = "Brain_Archive\\BRE_BehaviorShift.csv";
   int h = FileOpen(filename, FILE_WRITE|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
   {
      Print("[BRE] Cannot write behavior shift file.");
      return;
   }

   FileWrite(h,
             "year",
             "stop_hunt_intensity",
             "liquidity_void_freq",
             "volatility_regime",
             "killzone_shift",
             "behavior_shift_index");

   for(int y=0; y<20; y++)
   {
      if(count_year[y] == 0)
         continue;

      double sh  = stophunt_intensity[y] / count_year[y];
      double lv  = liquidity_void_freq[y] / count_year[y];
      double vol = volatility_regime[y] / count_year[y];
      double kz  = killzone_shift[y] / count_year[y];

      double behavior_index = (sh * 0.35) +
                              (lv * 0.25) +
                              (vol * 0.25) +
                              (MathAbs(kz - 1.5) * 0.15);

      FileWrite(h, base_year + y, sh, lv, vol, kz, behavior_index);
   }

   FileClose(h);
   Print("[BRE] Behavior Shift Research completed.");
}

void BRE_RunWeightScenarioBacktest()
{
   Print("[BRE] Weight Scenario Backtest started...");

   SetupResult setups[];
   if(!LoadSetupHistory(setups))
   {
      Print("[BRE] No setup history found.");
      return;
   }

   string filename = "Brain_Archive\\BRE_WeightScenarios.csv";
   int h = FileOpen(filename, FILE_WRITE|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
   {
      Print("[BRE] Cannot write weight scenarios.");
      return;
   }

   FileWrite(h,
      "scenario_id","swing_weight","scalp_weight","regime0","regime1","regime2",
      "emotion_weight","institution_weight","session0","session1","session2","session3",
      "day1","day2","day3","day4","day5","day6","day7","total_R","max_drawdown","stability_score","harmony_score"
   );

   int scenario_id = 0;

   for(double sw = 0.5; sw <= 3.0; sw += 0.5)
   {
      for(double sc = 0.5; sc <= 3.0; sc += 0.5)
      {
         BrainWeights w;
         BRLM_InitDefaultWeights(w);
         w.swing_weight = sw;
         w.scalp_weight = sc;

         for(int i=0; i<3; i++)
            w.regime_weight[i] = 1.0 + 0.5 * i;

         double total_R = 0.0;
         double max_dd = 0.0;
         double equity = 0.0;
         double peak = 0.0;

         for(int i=0; i<ArraySize(setups); i++)
         {
            int session_idx = BRLM_ClampIndex(setups[i].session, 0, 3);
            int day_idx = BRLM_ClampIndex(setups[i].day_of_week - 1, 0, 6);

            double R = setups[i].r_value;
            R *= w.session_weight[session_idx];
            R *= w.day_weight[day_idx];

            if(R > 0)
               R *= w.swing_weight;
            else
               R *= w.scalp_weight;

            total_R += R;
            equity += R;
            if(equity > peak)
               peak = equity;

            double dd = peak - equity;
            if(dd > max_dd)
               max_dd = dd;
         }

         double stability = total_R / (1.0 + max_dd);
         double harmony = 1.0 / (1.0 + MathAbs(sw - sc));

         FileWrite(h,
            scenario_id,
            w.swing_weight,
            w.scalp_weight,
            w.regime_weight[0],
            w.regime_weight[1],
            w.regime_weight[2],
            w.emotion_weight,
            w.institution_weight,
            w.session_weight[0],
            w.session_weight[1],
            w.session_weight[2],
            w.session_weight[3],
            w.day_weight[0], w.day_weight[1], w.day_weight[2], w.day_weight[3],
            w.day_weight[4], w.day_weight[5], w.day_weight[6],
            total_R,
            max_dd,
            stability,
            harmony
         );

         scenario_id++;
      }
   }

   FileClose(h);
   Print("[BRE] Weight Scenario Backtest completed.");
   BRE_SelectBestScenario();
}

void BRE_RunHarmonyDetector()
{
   Print("[BRE] Harmony Detector started...");

   double session_avgR[], session_win[], session_dd[];
   double day_avgR[], day_win[], day_dd[];

   if(!BRE_LoadSessionProfile(session_avgR, session_win, session_dd))
   {
      Print("[BRE] No session profile found.");
      return;
   }

   if(!BRE_LoadDayProfile(day_avgR, day_win, day_dd))
   {
      Print("[BRE] No day profile found.");
      return;
   }

   int years[];
   double behavior_index[];
   int year_count = BRE_LoadBehaviorShift(years, behavior_index);
   if(year_count == 0)
   {
      Print("[BRE] No behavior shift data.");
      return;
   }

   double current_session_score = 0.0;
   double current_day_score = 0.0;

   for(int i=0; i<4; i++)
      current_session_score += session_avgR[i] * 0.5 + session_win[i] * 0.5;

   for(int i=0; i<7; i++)
      current_day_score += day_avgR[i] * 0.5 + day_win[i] * 0.5;

   double current_behavior = behavior_index[year_count - 1];

   double best_score = 1e9;
   int best_year = -1;

   double historical_session_sum = 0.0;
   for(int i=0; i<4; i++)
      historical_session_sum += session_avgR[i];

   double historical_day_sum = 0.0;
   for(int i=0; i<7; i++)
      historical_day_sum += day_avgR[i];

   for(int i=0; i<year_count - 1; i++)
   {
      double diff_session = MathAbs(current_session_score - historical_session_sum);
      double diff_day = MathAbs(current_day_score - historical_day_sum);
      double diff_behavior = MathAbs(current_behavior - behavior_index[i]);

      double score = diff_session * 0.4 + diff_day * 0.3 + diff_behavior * 0.3;
      if(score < best_score)
      {
         best_score = score;
         best_year = years[i];
      }
   }

   string filename = "Brain_Archive\\BRE_HarmonyDetected.csv";
int h = FileOpen(filename, FILE_WRITE|FILE_CSV|FILE_COMMON, ",");
if(h != INVALID_HANDLE)
{
   MqlDateTime now_dt;
   TimeToStruct(TimeCurrent(), now_dt);

   FileWrite(h, "current_year", "closest_year", "distance_score");
   FileWrite(h, now_dt.year, best_year, best_score);
   FileClose(h);
}

   Print("[BRE] Harmony detected.");
}

//----------------------
// 10) Dashboard Engine
//----------------------
void BRE_GenerateDashboard()
{
   string out = "Brain_Archive\\BRE_Dashboard.txt";
   int h = FileOpen(out, FILE_WRITE|FILE_TXT|FILE_COMMON);

   if(h == INVALID_HANDLE)
   {
      Print("[BRE] Cannot write dashboard.");
      return;
   }

   FileWriteString(h, "==============================\n");
   FileWriteString(h, "   BRE DASHBOARD - SUMMARY\n");
   FileWriteString(h, "==============================\n\n");

   FileWriteString(h, ">>> SESSION PERFORMANCE\n");
   double avgR[], win[], dd[];
   if(BRE_LoadSessionProfile(avgR, win, dd))
   {
      for(int s=0; s<ArraySize(avgR); s++)
      {
         FileWriteString(h, StringFormat("Session %d -> AvgR=%.2f | Win=%.2f | DD=%.2f\n", s, avgR[s], win[s], dd[s]));
      }
   }
   FileWriteString(h, "\n");

   FileWriteString(h, ">>> DAY-OF-WEEK PERFORMANCE\n");
   double d_avgR[], d_win[], d_dd[];
   if(BRE_LoadDayProfile(d_avgR, d_win, d_dd))
   {
      for(int d=0; d<ArraySize(d_avgR); d++)
      {
         FileWriteString(h, StringFormat("Day %d -> AvgR=%.2f | Win=%.2f | DD=%.2f\n", d + 1, d_avgR[d], d_win[d], d_dd[d]));
      }
   }
   FileWriteString(h, "\n");

   FileWriteString(h, ">>> BEHAVIOR SHIFT (MULTI-YEAR)\n");
   int years[];
   double behavior[];
   int count = BRE_LoadBehaviorShift(years, behavior);
   for(int i=0; i<count; i++)
   {
      FileWriteString(h, StringFormat("%d -> BehaviorIndex=%.3f\n", years[i], behavior[i]));
   }
   FileWriteString(h, "\n");

   FileWriteString(h, ">>> SYMBOL RELATIONS\n");
   BRE_SymbolRelation rel[];
   if(BRE_LoadSymbolRelations(rel))
   {
      for(int i=0; i<ArraySize(rel); i++)
      {
         FileWriteString(h, StringFormat("%s <-> %s -> Corr=%.2f | Dir=%s | Anti=%.2f\n",
            rel[i].symbol_a, rel[i].symbol_b, rel[i].corr_R, rel[i].corr_direction, rel[i].anti_corr_score));
      }
   }
   FileWriteString(h, "\n");

   FileWriteString(h, ">>> HARMONY DETECTION\n");
   int current_year, closest_year;
   double score;
   if(BRE_LoadHarmony(current_year, closest_year, score))
   {
      FileWriteString(h, StringFormat("Current Year: %d\nClosest Harmony: %d\nDistance Score: %.4f\n", current_year, closest_year, score));
   }

   FileClose(h);
   Print("[BRE] Dashboard generated.");
}
