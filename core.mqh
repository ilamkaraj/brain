//+------------------------------------------------------------------+
//| core.mqh — The Central Intelligence Engine                       |
//| هستهٔ مغز: RL + Meta + Evolution + Multi-Agent + Fusion + Heal   |
//| BRLM = بازوی تحقیقاتی                                            |
//| brain = مدیر ارشد و هماهنگ‌کننده                                 |
//+------------------------------------------------------------------+

#include "BRLM.mqh"

// ------------------------------------------------------------
// 1) Core Types & Interfaces
// ------------------------------------------------------------
struct CoreConfig
{
   double base_learning_rate;
   bool   enable_meta;
   bool   enable_evolution;
   bool   enable_agents;
   bool   enable_fusion;
   bool   enable_self_heal;
};

struct CoreState
{
   double features[32];   // بردار ویژگی قابل‌گسترش
   int    feature_count;
};

struct CoreDecision
{
   string action;         // LONG / SHORT / SKIP
   double confidence;     // میزان اطمینان
};

// Minimal shared types used by core.mqh when compiled standalone
struct FusionBrainOutput
{
   double bre_score;
   double rl_score;
   double meta_score;
   double evo_score;
   double agent_score;
   string final_decision;
};

struct Agent
{
   string name;
   BrainWeights w;
   double confidence;
   double last_reward;
};

struct BrainGenome
{
   BrainWeights w;
   double fitness;
};

struct TradeHistory
{
   double r;
   double equity;
};

bool LoadTradeHistory(TradeHistory &hist[])
{
   ArrayResize(hist, 0);
   return true;
}

struct StrategyIntelligenceProfile;
struct StrategyRegimeProfile;
struct MetaFusionVector;
struct StrategyModel;
struct StrategyFeatures;
struct StrategySignals;

enum ENUM_MARKET_REGIME
{
   REGIME_RANGE = 0,
   REGIME_TREND = 1,
   REGIME_STOP_HUNT = 2,
   REGIME_VOLATILITY = 3
};

ENUM_MARKET_REGIME DetectMarketRegimeFromHistory()
{
   return REGIME_RANGE;
}

// API اصلی که brain از آن استفاده می‌کند
bool Core_Init(const CoreConfig &cfg);
void Core_OnNewNotebookRecord(const NotebookRecord &rec);
void Core_OnSetupClosed(const SetupResult &res);
CoreDecision Core_GetDecision(const NotebookRecord &rec);

// Forward declarations for shared helpers
void Core_BuildStateFromNotebook(const NotebookRecord &rec, CoreState &state);
void Core_EnrichStateWithBRE(CoreState &state);
void Core_OfflineLearnFromBRLM(const NotebookRecord &rec);

// ------------------------------------------------------------
// 2) Policy & Weights Layer — IMPLEMENTATION
// ------------------------------------------------------------

// مسیر فایل‌های وزن‌ها
#define CORE_WEIGHTS_FILE        "Brain_Core\\CoreWeights.csv"
#define CORE_WEIGHTS_BACKUP_FILE "Brain_Core\\CoreWeights_Backup.csv"


// ------------------------------
// بارگذاری وزن‌ها
// ------------------------------
bool Core_LoadWeights(BrainWeights &w)
{
   if(!FileIsExist(CORE_WEIGHTS_FILE, FILE_COMMON))
      return false;

   int h = FileOpen(CORE_WEIGHTS_FILE, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return false;

   w.swing_weight       = FileReadNumber(h);
   w.scalp_weight       = FileReadNumber(h);

   for(int i=0; i<3; i++)
      w.regime_weight[i] = FileReadNumber(h);

   for(int i=0; i<4; i++)
      w.session_weight[i] = FileReadNumber(h);

   for(int i=0; i<7; i++)
      w.day_weight[i] = FileReadNumber(h);

   w.emotion_weight     = FileReadNumber(h);
   w.institution_weight = FileReadNumber(h);

   FileClose(h);
   return true;
}


// ------------------------------
// ذخیره وزن‌ها
// ------------------------------
void Core_SaveWeights(const BrainWeights &w)
{
   int h = FileOpen(CORE_WEIGHTS_FILE, FILE_WRITE|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
   {
      Print("❌ [CORE] Cannot save weights.");
      return;
   }

   FileWrite(h,
      w.swing_weight,
      w.scalp_weight,
      w.regime_weight[0], w.regime_weight[1], w.regime_weight[2],
      w.session_weight[0], w.session_weight[1], w.session_weight[2], w.session_weight[3],
      w.day_weight[0], w.day_weight[1], w.day_weight[2], w.day_weight[3],
      w.day_weight[4], w.day_weight[5], w.day_weight[6],
      w.emotion_weight,
      w.institution_weight
   );

   FileClose(h);

   // ذخیره نسخهٔ پشتیبان
   int b = FileOpen(CORE_WEIGHTS_BACKUP_FILE, FILE_WRITE|FILE_CSV|FILE_COMMON, ",");
   if(b != INVALID_HANDLE)
   {
      FileWrite(b,
         w.swing_weight,
         w.scalp_weight,
         w.regime_weight[0], w.regime_weight[1], w.regime_weight[2],
         w.session_weight[0], w.session_weight[1], w.session_weight[2], w.session_weight[3],
         w.day_weight[0], w.day_weight[1], w.day_weight[2], w.day_weight[3],
         w.day_weight[4], w.day_weight[5], w.day_weight[6],
         w.emotion_weight,
         w.institution_weight
      );
      FileClose(b);
   }
}


// ------------------------------
// نرمال‌سازی وزن‌ها
// ------------------------------
void Core_NormalizeWeights(BrainWeights &w)
{
   double clamp = 0.1;

   w.swing_weight = MathMax(clamp, MathMin(w.swing_weight, 3.0));
   w.scalp_weight = MathMax(clamp, MathMin(w.scalp_weight, 3.0));

   for(int i=0; i<3; i++)
      w.regime_weight[i] = MathMax(clamp, MathMin(w.regime_weight[i], 3.0));

   for(int i=0; i<4; i++)
      w.session_weight[i] = MathMax(clamp, MathMin(w.session_weight[i], 3.0));

   for(int i=0; i<7; i++)
      w.day_weight[i] = MathMax(clamp, MathMin(w.day_weight[i], 3.0));

   w.emotion_weight     = MathMax(clamp, MathMin(w.emotion_weight, 3.0));
   w.institution_weight = MathMax(clamp, MathMin(w.institution_weight, 3.0));
}


// ------------------------------
// بارگذاری نسخهٔ پشتیبان
// ------------------------------
bool Core_LoadWeightsBackup(BrainWeights &w)
{
   if(!FileIsExist(CORE_WEIGHTS_BACKUP_FILE, FILE_COMMON))
      return false;

   int h = FileOpen(CORE_WEIGHTS_BACKUP_FILE, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return false;

   w.swing_weight       = FileReadNumber(h);
   w.scalp_weight       = FileReadNumber(h);

   for(int i=0; i<3; i++)
      w.regime_weight[i] = FileReadNumber(h);

   for(int i=0; i<4; i++)
      w.session_weight[i] = FileReadNumber(h);

   for(int i=0; i<7; i++)
      w.day_weight[i] = FileReadNumber(h);

   w.emotion_weight     = FileReadNumber(h);
   w.institution_weight = FileReadNumber(h);

   FileClose(h);
   return true;
}

// ------------------------------------------------------------
// 3) State & Context Layer — IMPLEMENTATION
// ------------------------------------------------------------

// تعداد ویژگی‌های قابل‌گسترش
#define CORE_MAX_FEATURES 64


// ------------------------------
// ساخت State اولیه از Notebook
// ------------------------------
void Core_BuildStateFromNotebook(const NotebookRecord &rec, CoreState &state)
{
   ArrayInitialize(state.features, 0.0);
   state.feature_count = 0;

   // ویژگی‌های پایه از brain
   state.features[state.feature_count++] = rec.swing_conviction;
   state.features[state.feature_count++] = rec.scalp_conviction;
   state.features[state.feature_count++] = rec.retail_emotional_index;
   state.features[state.feature_count++] = rec.institutional_activity;
   state.features[state.feature_count++] = rec.market_regime;
   state.features[state.feature_count++] = rec.session;
   state.features[state.feature_count++] = rec.day_of_week;

   // تصمیم قبلی (برای RL)
   state.features[state.feature_count++] = rec.decision;
}


// ------------------------------
// غنی‌سازی State با داده‌های BRE
// ------------------------------
void Core_EnrichStateWithBRE(CoreState &state)
{
   // 1) Harmony
   int current_year, closest_year;
   double harmony_score = 0.0;

   if(BRE_LoadHarmony(current_year, closest_year, harmony_score))
   {
      state.features[state.feature_count++] = harmony_score;
      state.features[state.feature_count++] = (double)closest_year;
   }

   // 2) Session Profile
   double s_avgR[4], s_win[4], s_dd[4];
   if(BRE_LoadSessionProfile(s_avgR, s_win, s_dd))
   {
      for(int i=0; i<4; i++)
      {
         state.features[state.feature_count++] = s_avgR[i];
         state.features[state.feature_count++] = s_win[i];
         state.features[state.feature_count++] = s_dd[i];
      }
   }

   // 3) Day Profile
   double d_avgR[7], d_win[7], d_dd[7];
   if(BRE_LoadDayProfile(d_avgR, d_win, d_dd))
   {
      for(int i=0; i<7; i++)
      {
         state.features[state.feature_count++] = d_avgR[i];
         state.features[state.feature_count++] = d_win[i];
         state.features[state.feature_count++] = d_dd[i];
      }
   }

   // 4) Behavior Shift
   int years[20];
   double behavior[20];
   int count = BRE_LoadBehaviorShift(years, behavior);

   if(count > 0)
   {
      state.features[state.feature_count++] = behavior[count - 1]; // آخرین رفتار
      if(count > 1)
         state.features[state.feature_count++] = behavior[count - 1] - behavior[count - 2]; // تغییر رفتار
   }

   // 5) وزن‌های یادگیری BRLM
   BrainWeights brlm_weights;
   if(LoadBrainWeights(brlm_weights))
   {
      state.features[state.feature_count++] = brlm_weights.swing_weight;
      state.features[state.feature_count++] = brlm_weights.scalp_weight;
      state.features[state.feature_count++] = brlm_weights.emotion_weight;
      state.features[state.feature_count++] = brlm_weights.institution_weight;
      state.features[state.feature_count++] = brlm_weights.regime_weight[0];
      state.features[state.feature_count++] = brlm_weights.regime_weight[1];
      state.features[state.feature_count++] = brlm_weights.regime_weight[2];
   }

   // 6) سری پاداش‌های اخیر از BRLM
   double recent_rewards[];
   if(BRE_LoadRecentRewards(recent_rewards))
   {
      int reward_count = ArraySize(recent_rewards);
      double reward_sum = 0.0;
      for(int i=0; i<reward_count; i++)
         reward_sum += recent_rewards[i];

      state.features[state.feature_count++] = (reward_count > 0 ? reward_sum / reward_count : 0.0);
      if(reward_count > 1)
         state.features[state.feature_count++] = recent_rewards[reward_count - 1] - recent_rewards[reward_count - 2];
   }

   // 7) محدودیت ایمنی
   if(state.feature_count > CORE_MAX_FEATURES)
      state.feature_count = CORE_MAX_FEATURES;
}

void Core_OfflineLearnFromBRLM(const NotebookRecord &rec)
{
   SetupResult setups[];
   if(!LoadSetupHistory(setups))
      return;

   for(int i=0; i<ArraySize(setups); i++)
   {
      if(setups[i].decision_id == rec.decision_id)
      {
         UpdateStrategyWeights(rec, setups[i]);
         return;
      }
   }

   LearnFromHistory();
}


// ------------------------------------------------------------
// 4) Reinforcement Learning Engine — IMPLEMENTATION
// ------------------------------------------------------------

// ------------------------------
// ساخت State مخصوص RL
// ------------------------------
void RL_BuildState(const NotebookRecord &rec, double &state[])
{
   ArrayResize(state, 8);

   state[0] = rec.swing_conviction;
   state[1] = rec.scalp_conviction;
   state[2] = rec.retail_emotional_index;
   state[3] = rec.institutional_activity;
   state[4] = rec.market_regime;
   state[5] = rec.session;
   state[6] = rec.day_of_week;
   state[7] = rec.decision; // اکشن قبلی
}


// ------------------------------
// تابع پاداش RL
// ------------------------------
double RL_Reward(const SetupResult &res)
{
   double R = res.r_value;

   // پاداش منفی برای ستاپ رد شده
   if(res.state == SETUP_REJECT)
      return -0.1;

   // محدودسازی پاداش
   if(R > 3.0)  R = 3.0;
   if(R < -3.0) R = -3.0;

   return R;
}


// ------------------------------
// به‌روزرسانی سیاست (Policy Gradient سبک)
// ------------------------------
void RL_UpdatePolicy(const double &state[], double reward, BrainWeights &w)
{
   double lr = Core_GlobalLearningRate; // از Meta-Learning می‌آید

   // وزن‌های اصلی
   w.swing_weight += lr * reward * state[0];
   w.scalp_weight += lr * reward * state[1];

   // احساسات
   w.emotion_weight     += lr * reward * state[2];
   w.institution_weight += lr * reward * state[3];

   // رژیم
   int regime = (int)state[4];
   w.regime_weight[regime] += lr * reward;

   // سشن
   int session = (int)state[5];
   w.session_weight[session] += lr * reward;

   // روز هفته
   int day = (int)state[6] - 1;
   w.day_weight[day] += lr * reward;

   // نرمال‌سازی
   Core_NormalizeWeights(w);

   // ذخیره
   Core_SaveWeights(w);
}


// ------------------------------
// Experience Replay
// ------------------------------
void RL_ExperienceReplay()
{
   NotebookRecord notebook[];
   SetupResult    setups[];

   if(!LoadNotebook(notebook)) return;
   if(!LoadSetupHistory(setups)) return;

   BrainWeights w;
   Core_LoadWeights(w);

   for(int i=0; i<ArraySize(notebook); i++)
   {
      string id = notebook[i].decision_id;

      for(int j=0; j<ArraySize(setups); j++)
      {
         if(setups[j].decision_id == id)
         {
            double state[];
            RL_BuildState(notebook[i], state);

            double reward = RL_Reward(setups[j]);

            RL_UpdatePolicy(state, reward, w);
            break;
         }
      }
   }

   Print("🤖 [CORE-RL] Experience Replay completed.");
}


// ------------------------------------------------------------
// 5) Meta-Learning Layer — IMPLEMENTATION
// ------------------------------------------------------------

// نرخ یادگیری جهانی که RL از آن استفاده می‌کند
double Core_GlobalLearningRate = 0.01;


// ------------------------------
// تحلیل روند پاداش‌ها
// ------------------------------
double META_RewardTrend(const double &rewards[])
{
   int n = ArraySize(rewards);
   if(n < 5)
      return 0.0;

   double trend = 0.0;

   for(int i=1; i<n; i++)
      trend += rewards[i] - rewards[i-1];

   return trend / n;
}


// ------------------------------
// تنظیم نرخ یادگیری
// ------------------------------
double META_AdjustLearningRate(double lr, double trend)
{
   if(trend > 0.1)
      lr *= 1.1;   // یادگیری خوب → سریع‌تر

   else if(trend < -0.1)
      lr *= 0.9;   // یادگیری بد → آهسته‌تر

   // محدودیت‌های ایمنی
   lr = MathMax(0.001, MathMin(lr, 0.1));

   return lr;
}


// ------------------------------
// ارزیابی سیاست فعلی
// ------------------------------
double META_PolicyScore(const BrainWeights &w)
{
   double score = 0.0;

   for(int i=0; i<3; i++)
      score += w.regime_weight[i];

   for(int i=0; i<4; i++)
      score += w.session_weight[i];

   for(int i=0; i<7; i++)
      score += w.day_weight[i];

   score += w.swing_weight + w.scalp_weight;
   score += w.emotion_weight + w.institution_weight;

   return score;
}


// ------------------------------
// به‌روزرسانی قوانین یادگیری
// ------------------------------
void META_UpdateLearningRules()
{
   double rewards[];
   BRE_LoadRecentRewards(rewards); // از BRLM می‌آید

   double trend = META_RewardTrend(rewards);

   BrainWeights w;
   Core_LoadWeights(w);

   double new_lr = META_AdjustLearningRate(Core_GlobalLearningRate, trend);

   double policy_score = META_PolicyScore(w);

   // گزارش داخلی (برای Debug یا Insight Engine)
   PrintFormat("🧠 [CORE-META] Trend=%.4f | LR=%.4f | PolicyScore=%.4f",
               trend, new_lr, policy_score);

   // اعمال نرخ یادگیری جدید
   Core_GlobalLearningRate = new_lr;
}


// ------------------------------------------------------------
// 6) Evolutionary Engine — IMPLEMENTATION
// ------------------------------------------------------------

// جمعیت ژنتیکی
#define EVO_POP_SIZE 10


// ------------------------------
// Mutation — ایجاد جهش کوچک
// ------------------------------
void EVO_Mutate(BrainWeights &w)
{
   double m = 0.05;

   w.swing_weight       += (MathRand()/32767.0 - 0.5) * m;
   w.scalp_weight       += (MathRand()/32767.0 - 0.5) * m;
   w.emotion_weight     += (MathRand()/32767.0 - 0.5) * m;
   w.institution_weight += (MathRand()/32767.0 - 0.5) * m;

   for(int i=0; i<3; i++)
      w.regime_weight[i] += (MathRand()/32767.0 - 0.5) * m;

   for(int i=0; i<4; i++)
      w.session_weight[i] += (MathRand()/32767.0 - 0.5) * m;

   for(int i=0; i<7; i++)
      w.day_weight[i] += (MathRand()/32767.0 - 0.5) * m;

   Core_NormalizeWeights(w);
}


// ------------------------------
// Crossover — ترکیب دو مغز
// ------------------------------
BrainWeights EVO_Crossover(const BrainWeights &a, const BrainWeights &b)
{
   BrainWeights c;

   c.swing_weight = (a.swing_weight + b.swing_weight) / 2.0;
   c.scalp_weight = (a.scalp_weight + b.scalp_weight) / 2.0;

   for(int i=0; i<3; i++)
      c.regime_weight[i] = (a.regime_weight[i] + b.regime_weight[i]) / 2.0;

   for(int i=0; i<4; i++)
      c.session_weight[i] = (a.session_weight[i] + b.session_weight[i]) / 2.0;

   for(int i=0; i<7; i++)
      c.day_weight[i] = (a.day_weight[i] + b.day_weight[i]) / 2.0;

   c.emotion_weight     = (a.emotion_weight + b.emotion_weight) / 2.0;
   c.institution_weight = (a.institution_weight + b.institution_weight) / 2.0;

   Core_NormalizeWeights(c);
   return c;
}


// ------------------------------
// Fitness Evaluation — تست کیفیت مغز
// ------------------------------
double EVO_Fitness(const BrainWeights &w)
{
   SetupResult setups[];
   LoadSetupHistory(setups);

   double total_R = 0;
   double dd = 0;
   double equity = 0;
   double peak = 0;

   for(int i=0; i<ArraySize(setups); i++)
   {
      double R = setups[i].r_value;

      // وزن‌دهی بر اساس سیاست
      R *= w.session_weight[ setups[i].session ];
      R *= w.day_weight[ setups[i].day_of_week - 1 ];

      if(R > 0) R *= w.swing_weight;
      else      R *= w.scalp_weight;

      total_R += R;

      equity += R;
      if(equity > peak) peak = equity;
      double d = peak - equity;
      if(d > dd) dd = d;
   }

   // Fitness = سود - جریمهٔ افت سرمایه
   return total_R - dd * 0.5;
}


// ------------------------------
// Self‑Rewrite — بازنویسی مغز با بهترین نسخه
// ------------------------------
void EVO_SelfRewrite()
{
   BrainWeights base;
   Core_LoadWeights(base);

   BrainGenome pop[EVO_POP_SIZE];

   // تولید جمعیت اولیه
   for(int i=0; i<EVO_POP_SIZE; i++)
   {
      pop[i].w = base;
      EVO_Mutate(pop[i].w);
      pop[i].fitness = EVO_Fitness(pop[i].w);
   }

   // انتخاب بهترین
   int best = 0;
   for(int i=1; i<EVO_POP_SIZE; i++)
      if(pop[i].fitness > pop[best].fitness)
         best = i;

   // بازنویسی مغز
   Core_SaveWeights(pop[best].w);

   Print("🧬 [CORE-EVO] Brain self-evolved successfully.");
}

// ------------------------------------------------------------
// 7) Multi-Agent Layer — IMPLEMENTATION
// ------------------------------------------------------------

#define AGENT_COUNT 5

Agent agents[AGENT_COUNT];


// ------------------------------
// مقداردهی اولیه Agents
// ------------------------------
void Agents_Init()
{
   string names[AGENT_COUNT] =
   {
      "Trend",
      "Range",
      "StopHunt",
      "Volatility",
      "Institutional"
   };

   BrainWeights base;
   Core_LoadWeights(base);

   for(int i=0; i<AGENT_COUNT; i++)
   {
      agents[i].name        = names[i];
      agents[i].w           = base;     // هر Agent نسخهٔ خودش را دارد
      agents[i].confidence  = 1.0;
      agents[i].last_reward = 0.0;
   }
}


// ------------------------------
// State اختصاصی هر Agent
// ------------------------------
double TrendState(const NotebookRecord &rec)
{
   return rec.swing_conviction;
}

double RangeState(const NotebookRecord &rec)
{
   return 1.0 - rec.swing_conviction;
}

double StopHuntState(const NotebookRecord &rec)
{
   return rec.retail_emotional_index;
}

double VolatilityState(const NotebookRecord &rec)
{
   return rec.institutional_activity;
}

double InstitutionalState(const NotebookRecord &rec)
{
   return rec.institutional_activity * 1.5;
}


// ------------------------------
// Reward اختصاصی هر Agent
// ------------------------------
double AgentReward(const SetupResult &res, const string &agent)
{
   double R = res.r_value;

   if(agent == "Trend"        && res.r_value > 1.5) R *= 1.2;
   if(agent == "Range"        && res.r_value < 1.0) R *= 1.2;
   if(agent == "StopHunt"     && res.r_value < -1.0) R *= 1.3;
   if(agent == "Volatility"   && MathAbs(res.r_value) > 2.0) R *= 1.3;
   if(agent == "Institutional"&& res.r_value > 0 && res.session == 1) R *= 1.4;

   return R;
}


// ------------------------------
// Update Rule اختصاصی هر Agent
// ------------------------------
void AgentUpdate(Agent &a, double state, double reward)
{
   double lr = Core_GlobalLearningRate;

   // وزن‌های اصلی
   a.w.swing_weight += lr * reward * state;
   a.w.scalp_weight += lr * reward * (1.0 - state);

   // اعتماد Agent
   a.confidence = 0.9 * a.confidence + 0.1 * reward;
   a.last_reward = reward;

   Core_NormalizeWeights(a.w);
}


// ------------------------------
// تصمیم‌گیری جمعی Agents
// ------------------------------
string AgentsConsensus()
{
   int best = 0;

   for(int i=1; i<AGENT_COUNT; i++)
      if(agents[i].confidence > agents[best].confidence)
         best = i;

   return agents[best].name;
}

// ------------------------------------------------------------
// 8) Multi-Agent Communication Layer — IMPLEMENTATION
// ------------------------------------------------------------


// ------------------------------
// ساختار پیام بین Agents
// ------------------------------
struct AgentMessage
{
   string from;
   string to;
   string type;   // STATE / WARNING / SUPPORT / ALERT
   double value;  // شدت پیام
   string text;   // توضیح پیام
};


// ------------------------------
// Broadcast — پیام عمومی
// ------------------------------
void AgentBroadcast(const Agent &a, AgentMessage &msg)
{
   msg.from = a.name;
   msg.to   = "ALL";
   msg.type = "STATE";
   msg.value= a.confidence;
   msg.text = "Confidence update.";
}


// ------------------------------
// Direct Message — پیام خصوصی
// ------------------------------
void AgentDirectMessage(const Agent &from, Agent &to, const string &type, double value)
{
   if(type == "WARNING")
   {
      to.confidence -= value;
      to.last_reward -= value * 0.5;
   }

   if(type == "SUPPORT")
   {
      to.confidence += value;
   }

   if(type == "ALERT")
   {
      to.last_reward -= value;
   }

   // محدودیت ایمنی
   if(to.confidence < -5) to.confidence = -5;
   if(to.confidence >  5) to.confidence =  5;
}


// ------------------------------
// چرخهٔ کامل ارتباط Agents
// ------------------------------
void MultiAgentCommunicationCycle()
{
   AgentMessage msg;

   // 1) Broadcast همه Agents
   for(int i=0; i<AGENT_COUNT; i++)
      AgentBroadcast(agents[i], msg);

   // 2) پیام‌های خصوصی (قوانین پایه)
   // StopHunt → Trend: هشدار حرکت فیک
   AgentDirectMessage(agents[2], agents[0], "WARNING", 0.1);

   // Institutional → Range: هشدار تغییر رفتار بانک‌ها
   AgentDirectMessage(agents[4], agents[1], "ALERT", 0.2);

   // Volatility → Trend: حمایت در Breakout
   AgentDirectMessage(agents[3], agents[0], "SUPPORT", 0.1);

   // 3) پیام‌های قابل‌گسترش (آینده)
   // اینجا می‌تونیم قوانین جدید اضافه کنیم

   Print("🗣️ [CORE-COM] Multi-Agent communication cycle completed.");
}

// ------------------------------------------------------------
// 9) Fusion Layer — IMPLEMENTATION
// ------------------------------------------------------------


// ------------------------------
// خروجی BRE Brain
// ------------------------------
double Fusion_BRE()
{
   double harmony = 0.0;
   int current, closest;

   if(BRE_LoadHarmony(current, closest, harmony))
      return 1.0 - harmony;  // هرچه هارمونی بیشتر → امتیاز بیشتر

   return 0.0;
}


// ------------------------------
// خروجی RL Brain
// ------------------------------
double Fusion_RL(const SetupResult &res)
{
   double R = res.r_value;

   if(R > 3.0)  R = 3.0;
   if(R < -3.0) R = -3.0;

   return R / 3.0; // نرمال‌سازی
}


// ------------------------------
// خروجی Meta Brain
// ------------------------------
double Fusion_Meta()
{
   double rewards[];
   BRE_LoadRecentRewards(rewards);

   return META_RewardTrend(rewards);
}


// ------------------------------
// خروجی Evolution Brain
// ------------------------------
double Fusion_EVO()
{
   BrainWeights w;
   Core_LoadWeights(w);

   return EVO_Fitness(w) / 10.0; // نرمال‌سازی
}


// ------------------------------
// خروجی Multi-Agent Brain
// ------------------------------
double Fusion_Agent()
{
   double sum = 0.0;

   for(int i=0; i<AGENT_COUNT; i++)
      sum += agents[i].confidence;

   return sum / AGENT_COUNT;
}


// ------------------------------
// ترکیب همهٔ مغزها
// ------------------------------
FusionBrainOutput Fusion_Combine(const SetupResult &res)
{
   FusionBrainOutput out;

   out.bre_score   = Fusion_BRE();
   out.rl_score    = Fusion_RL(res);
   out.meta_score  = Fusion_Meta();
   out.evo_score   = Fusion_EVO();
   out.agent_score = Fusion_Agent();

   // وزن‌دهی پویا (قابل‌گسترش)
   double w_bre   = 0.25;
   double w_rl    = 0.25;
   double w_meta  = 0.15;
   double w_evo   = 0.15;
   double w_agent = 0.20;

   double final_score =
         out.bre_score   * w_bre +
         out.rl_score    * w_rl +
         out.meta_score  * w_meta +
         out.evo_score   * w_evo +
         out.agent_score * w_agent;

   // تصمیم نهایی
   if(final_score > 0.2)
      out.final_decision = "LONG";
   else if(final_score < -0.2)
      out.final_decision = "SHORT";
   else
      out.final_decision = "SKIP";

   return out;
}


// ------------------------------
// چرخهٔ کامل Fusion
// ------------------------------
void MultiBrainFusionCycle()
{
   NotebookRecord notebook[];
   SetupResult setups[];

   if(!LoadNotebook(notebook)) return;
   if(!LoadSetupHistory(setups)) return;

   for(int i=0; i<ArraySize(notebook); i++)
   {
      string id = notebook[i].decision_id;

      for(int j=0; j<ArraySize(setups); j++)
      {
         if(setups[j].decision_id == id)
         {
            FusionBrainOutput out = Fusion_Combine(setups[j]);

            PrintFormat("🧠 [CORE-FUSION] %s | BRE=%.3f | RL=%.3f | META=%.3f | EVO=%.3f | AG=%.3f",
                        out.final_decision,
                        out.bre_score,
                        out.rl_score,
                        out.meta_score,
                        out.evo_score,
                        out.agent_score);

            break;
         }
      }
   }
}

// ------------------------------------------------------------
// 10) Self-Healing Layer — IMPLEMENTATION
// ------------------------------------------------------------


// ------------------------------
// تشخیص انحراف وزن‌ها
// ------------------------------
bool SH_IsWeightCorrupted(const BrainWeights &w)
{
   if(w.swing_weight < 0.05 || w.swing_weight > 5.0) return true;
   if(w.scalp_weight < 0.05 || w.scalp_weight > 5.0) return true;

   for(int i=0; i<3; i++)
      if(w.regime_weight[i] < 0.05 || w.regime_weight[i] > 5.0)
         return true;

   for(int i=0; i<4; i++)
      if(w.session_weight[i] < 0.05 || w.session_weight[i] > 5.0)
         return true;

   for(int i=0; i<7; i++)
      if(w.day_weight[i] < 0.05 || w.day_weight[i] > 5.0)
         return true;

   if(w.emotion_weight < 0.05 || w.emotion_weight > 5.0) return true;
   if(w.institution_weight < 0.05 || w.institution_weight > 5.0) return true;

   return false;
}


// ------------------------------
// تشخیص رفتار غیرعادی
// ------------------------------
bool SH_IsBehaviorAnomalous(double &recent_rewards[])
{
   int n = ArraySize(recent_rewards);
   if(n < 10) return false;

   double mean = 0.0;
   for(int i=0; i<n; i++)
      mean += recent_rewards[i];
   mean /= n;

   double last = recent_rewards[n - 1];

   return (last < mean - 1.5 || last > mean + 1.5);
}


// ------------------------------
// تعمیر خودکار وزن‌ها
// ------------------------------
void SH_AutoRepair(BrainWeights &w)
{
   double clamp = 0.1;

   w.swing_weight = MathMax(clamp, MathMin(w.swing_weight, 3.0));
   w.scalp_weight = MathMax(clamp, MathMin(w.scalp_weight, 3.0));

   for(int i=0; i<3; i++)
      w.regime_weight[i] = MathMax(clamp, MathMin(w.regime_weight[i], 3.0));

   for(int i=0; i<4; i++)
      w.session_weight[i] = MathMax(clamp, MathMin(w.session_weight[i], 3.0));

   for(int i=0; i<7; i++)
      w.day_weight[i] = MathMax(clamp, MathMin(w.day_weight[i], 3.0));

   w.emotion_weight     = MathMax(clamp, MathMin(w.emotion_weight, 3.0));
   w.institution_weight = MathMax(clamp, MathMin(w.institution_weight, 3.0));

   Core_SaveWeights(w);

   Print("🔧 [CORE-HEAL] Auto-repair applied to weights.");
}


// ------------------------------
// بازگردانی نسخهٔ سالم
// ------------------------------
void SH_Rollback()
{
   BrainWeights backup;

   if(Core_LoadWeightsBackup(backup))
   {
      Core_SaveWeights(backup);
      Print("🛠️ [CORE-HEAL] Rolled back to last healthy version.");
   }
   else
   {
      Print("⚠️ [CORE-HEAL] No backup found for rollback.");
   }
}


// ------------------------------
// بازسازی کامل مغز
// ------------------------------
void SH_Reconstruct()
{
   BrainWeights w;

   w.swing_weight = 1.0;
   w.scalp_weight = 1.0;

   for(int i=0; i<3; i++) w.regime_weight[i] = 1.0;
   for(int i=0; i<4; i++) w.session_weight[i] = 1.0;
   for(int i=0; i<7; i++) w.day_weight[i] = 1.0;

   w.emotion_weight     = 1.0;
   w.institution_weight = 1.0;

   Core_SaveWeights(w);

   Print("🧱 [CORE-HEAL] Brain fully reconstructed.");
}


// ------------------------------
// چرخهٔ کامل Self-Healing
// ------------------------------
void BrainSelfHealingCycle()
{
   BrainWeights w;
   Core_LoadWeights(w);

   double rewards[];
   BRE_LoadRecentRewards(rewards);

   bool corrupted = SH_IsWeightCorrupted(w);
   bool anomalous = SH_IsBehaviorAnomalous(rewards);

   // خرابی شدید → بازسازی کامل
   if(corrupted && anomalous)
   {
      SH_Reconstruct();
      return;
   }

   // خرابی وزن‌ها → تعمیر
   if(corrupted)
   {
      SH_AutoRepair(w);
      return;
   }

   // رفتار غیرعادی → rollback
   if(anomalous)
   {
      SH_Rollback();
      return;
   }

   Print("💚 [CORE-HEAL] Brain is healthy.");
}


// ------------------------------------------------------------
// 11) Core Orchestrator — IMPLEMENTATION
// ------------------------------------------------------------


// ------------------------------
// مقداردهی اولیه core
// ------------------------------
bool Core_Init(const CoreConfig &cfg)
{
   // تنظیمات
   Core_GlobalLearningRate = cfg.base_learning_rate;

   // بارگذاری وزن‌ها
   BrainWeights w;
   if(!Core_LoadWeights(w))
   {
      Print("⚠️ [CORE] No weights found. Creating default weights...");
      SH_Reconstruct(); // ساخت وزن‌های اولیه
   }

   // مقداردهی Agents
   if(cfg.enable_agents)
      Agents_Init();

   Print("🧠 [CORE] Initialization completed.");
   return true;
}


// ------------------------------
// ساخت state مشترک برای پردازش notebook
// ------------------------------
void Core_BuildRuntimeState(const NotebookRecord &rec, CoreState &state)
{
   Core_BuildStateFromNotebook(rec, state);
   Core_EnrichStateWithBRE(state);
}

// ------------------------------
// دریافت رکورد جدید از brain (NotebookRecord)
// ------------------------------
void Core_OnNewNotebookRecord(const NotebookRecord &rec)
{
   if(rec.decision_id == "")
      return;

   CoreState state;
   Core_BuildRuntimeState(rec, state);

   Core_OfflineLearnFromBRLM(rec);

   PrintFormat("🧠 [CORE] Notebook record processed: %s", rec.decision_id);
}


// ------------------------------
// دریافت نتیجهٔ ستاپ بسته‌شده
// ------------------------------
void Core_OnSetupClosed(const SetupResult &res)
{
   // RL یادگیری می‌کند
   double state[];
   NotebookRecord rec = res.notebook_record;
   RL_BuildState(rec, state);

   double reward = RL_Reward(res);

   BrainWeights w;
   Core_LoadWeights(w);

   RL_UpdatePolicy(state, reward, w);
}


// ------------------------------
// تصمیم‌گیری نهایی core
// ------------------------------
CoreDecision Core_GetDecision(const NotebookRecord &rec)
{
   CoreDecision out;
   out.action = "SKIP";
   out.confidence = 0.0;

   // 1) ساخت State
   CoreState state;
   Core_BuildRuntimeState(rec, state);

   // 2) انتخاب ویژگی‌ها
   StrategyFeatures f;
   STR_FeatureSelection(state, f);

   // 3) تولید سیگنال‌ها
   StrategySignals s;
   STR_GenerateSignals(f, s);

   // 4) ساخت مدل استراتژی
   StrategyModel model;
   STR_ComposeStrategy(s, model);

   // 5) ساخت پروفایل هوش استراتژی فعلی
   StrategyIntelligenceProfile p;
   STRI_BuildProfile(model, p);

   // 6) بازیابی بهترین پروفایل گذشته
   StrategyIntelligenceProfile best;
   bool has_best = STRI_RetrieveBest(best);

   double memory_boost = 0.0;

   if(has_best)
   {
      // اگر نوع استراتژی مشابه باشد → تقویت
      if(best.type == p.type)
         memory_boost += 0.2 * best.stability;

      // اگر forecast گذشته بهتر باشد → تقویت
      if(best.forecast_score > p.forecast_score)
         memory_boost += 0.2;

      // اگر ریسک گذشته کمتر باشد → تقویت
      if(best.risk_level < p.risk_level)
         memory_boost += 0.1;
   }

   // 7) پیدا کردن نتیجهٔ ستاپ برای Fusion
   SetupResult setups[];
   LoadSetupHistory(setups);

   SetupResult last_res;
   bool found = false;

   for(int i=0; i<ArraySize(setups); i++)
   {
      if(setups[i].decision_id == rec.decision_id)
      {
         last_res = setups[i];
         found = true;
         break;
      }
   }

   if(!found)
   {
      out.action = "SKIP";
      return out;
   }

   // 8) اجرای Fusion
   FusionBrainOutput fusion = Fusion_Combine(last_res);

   // 9) ترکیب Intelligence + Memory + Fusion
   double final_score =
         0.5 * fusion.rl_score +
         0.3 * fusion.agent_score +
         0.2 * (p.forecast_score - p.risk_level) +
         memory_boost;

   // 10) تصمیم نهایی
   if(final_score > 0.2)
      out.action = "LONG";
   else if(final_score < -0.2)
      out.action = "SHORT";
   else
      out.action = "SKIP";

   // 11) اعتماد نهایی
   out.confidence =
      (fusion.bre_score + fusion.rl_score + fusion.meta_score +
       fusion.evo_score + fusion.agent_score +
       p.stability + p.robustness + memory_boost) / 8.0;

   return out;
}



// ------------------------------
// چرخهٔ روزانه core
// ------------------------------
void Core_DailyCycle()
{
   // یادگیری RL از تاریخچه
   RL_ExperienceReplay();

   // یادگیری آفلاین از BRLM
   LearnFromHistory();

   // Meta-Learning
   META_UpdateLearningRules();

   // ارتباط Agents
   MultiAgentCommunicationCycle();

   // Self-Healing
   BrainSelfHealingCycle();

   Print("🌅 [CORE] Daily cycle completed.");
}


// ------------------------------
// چرخهٔ ماهانه core
// ------------------------------
void Core_MonthlyCycle()
{
   // تکامل ژنتیکی
   EVO_SelfRewrite();

   // همگام‌سازی با BRLM (پژوهش‌های جدید)
   LearnFromHistory();
   BRE_SelectBestScenario();

   Print("📆 [CORE] Monthly cycle completed.");
}
// ------------------------------------------------------------
// 12) Strategy Engine — Skeleton
// ------------------------------------------------------------


// ------------------------------
// 1) Feature Selection Engine
// ------------------------------
struct StrategyFeatures
{
   double selected[32];
   int count;
};

void STR_FeatureSelection(const CoreState &state, StrategyFeatures &out)
{
   out.count = 0;

   // انتخاب ویژگی‌های مهم
   for(int i=0; i<state.feature_count; i++)
   {
      if(MathAbs(state.features[i]) > 0.05)
         out.selected[out.count++] = state.features[i];
   }
}

// ------------------------------
// 2) Signal Generator
// ------------------------------
struct StrategySignals
{
   double trend_signal;
   double range_signal;
   double stophunt_signal;
   double volatility_signal;
   double institutional_signal;
};

void STR_GenerateSignals(const StrategyFeatures &f, StrategySignals &s)
{
   s.trend_signal        = agents[0].confidence;
   s.range_signal        = agents[1].confidence;
   s.stophunt_signal     = agents[2].confidence;
   s.volatility_signal   = agents[3].confidence;
   s.institutional_signal= agents[4].confidence;
}



// ------------------------------
// 3) Strategy Composer
// ------------------------------
struct StrategyModel
{
   double weights[16];
   int count;
};

void STR_ComposeStrategy(const StrategySignals &s, StrategyModel &model)
{
   model.count = 5;

   model.weights[0] = s.trend_signal;
   model.weights[1] = s.range_signal;
   model.weights[2] = s.stophunt_signal;
   model.weights[3] = s.volatility_signal;
   model.weights[4] = s.institutional_signal;
}

// ------------------------------
// 4) Strategy Evaluator
// ------------------------------
double STR_EvaluateStrategy(const StrategyModel &model)
{
   double score = 0.0;

   for(int i=0; i<model.count; i++)
      score += model.weights[i];

   return score / model.count;
}



// ------------------------------
// 5) Strategy Optimizer
// ------------------------------
void STR_OptimizeStrategy(StrategyModel &model)
{
   for(int i=0; i<model.count; i++)
      model.weights[i] = MathMax(-3.0, MathMin(model.weights[i], 3.0));
}



// ------------------------------
// 6) Strategy Decision Engine
// ------------------------------
string STR_FinalDecision(const StrategyModel &model, const FusionBrainOutput &fusion)
{
   double strategy_score = STR_EvaluateStrategy(model);

   double final = 0.6 * strategy_score + 0.4 * fusion.rl_score;

   if(final > 0.2) return "LONG";
   if(final < -0.2) return "SHORT";
   return "SKIP";
}

// ------------------------------------------------------------
// 13) Strategy Evolution Layer — IMPLEMENTATION
// ------------------------------------------------------------

#define STR_POP_SIZE 12


// ------------------------------
// Strategy Genome
// ------------------------------
struct StrategyGenome
{
   StrategyModel model;
   double fitness;
};


// ------------------------------
// Mutation — جهش استراتژی
// ------------------------------
void STR_Mutate(StrategyModel &m)
{
   double mrate = 0.1;

   for(int i=0; i<m.count; i++)
   {
      m.weights[i] += (MathRand()/32767.0 - 0.5) * mrate;
      m.weights[i] = MathMax(-3.0, MathMin(m.weights[i], 3.0));
   }
}


// ------------------------------
// Crossover — ترکیب دو استراتژی
// ------------------------------
StrategyModel STR_Crossover(const StrategyModel &a, const StrategyModel &b)
{
   StrategyModel c;
   c.count = a.count;

   for(int i=0; i<c.count; i++)
      c.weights[i] = (a.weights[i] + b.weights[i]) / 2.0;

   return c;
}


// ------------------------------
// Fitness Evaluation — ارزیابی کیفیت استراتژی
// ------------------------------
double STR_Fitness(const StrategyModel &m)
{
   SetupResult setups[];
   LoadSetupHistory(setups);

   double score = 0.0;

   for(int i=0; i<ArraySize(setups); i++)
   {
      double R = setups[i].r_value;

      // وزن‌دهی بر اساس استراتژی
      for(int j=0; j<m.count; j++)
         R *= m.weights[j];

      score += R;
   }

   return score;
}


// ------------------------------
// Self‑Rewrite — بازنویسی استراتژی با بهترین نسخه
// ------------------------------
void STR_SelfRewrite()
{
   StrategyModel base;
   base.count = 5;

   // بارگذاری مدل فعلی از Agents
   base.weights[0] = agents[0].confidence;
   base.weights[1] = agents[1].confidence;
   base.weights[2] = agents[2].confidence;
   base.weights[3] = agents[3].confidence;
   base.weights[4] = agents[4].confidence;

   StrategyGenome pop[STR_POP_SIZE];

   // تولید جمعیت اولیه
   for(int i=0; i<STR_POP_SIZE; i++)
   {
      pop[i].model = base;
      STR_Mutate(pop[i].model);
      pop[i].fitness = STR_Fitness(pop[i].model);
   }

   // انتخاب بهترین
   int best = 0;
   for(int i=1; i<STR_POP_SIZE; i++)
      if(pop[i].fitness > pop[best].fitness)
         best = i;

   // اعمال بهترین استراتژی به Agents
   for(int i=0; i<5; i++)
      agents[i].confidence = pop[best].model.weights[i];

   Print("🧬 [CORE-STR-EVO] Strategy evolved successfully.");
}


// ------------------------------
// چرخهٔ تکامل استراتژی
// ------------------------------
void StrategyEvolutionCycle()
{
   // 1) تکامل استراتژی
   STR_SelfRewrite();

   // 2) ساخت مدل جدید
   StrategyModel m;
   m.count = 5;
   for(int i=0; i<5; i++)
      m.weights[i] = agents[i].confidence;

   // 3) تشخیص رژیم فعلی
   ENUM_MARKET_REGIME regime = DetectMarketRegimeFromHistory();

   // 4) Regime Mapping
   StrategyRegimeMappingCycle(m, regime);

   // 5) ذخیره در حافظهٔ استراتژی
   StrategyMemoryCycle(m);

   // 6) ذخیره در حافظهٔ هوش استراتژی
   StrategyIntelligenceProfile p;
   STRI_BuildProfile(m, p);
   StrategyIntelligenceMemoryCycle(p);
}


// ------------------------------------------------------------
// 14) Strategy Memory Layer — IMPLEMENTATION
// ------------------------------------------------------------

#define STR_MEMORY_FILE "Brain_Core\\StrategyMemory.csv"
#define STR_MAX_MEMORY  50


// ------------------------------
// ذخیرهٔ یک نسخه از استراتژی
// ------------------------------
void STR_SaveSnapshot(const StrategyModel &m, double fitness)
{
   int h = FileOpen(STR_MEMORY_FILE, FILE_READ|FILE_WRITE|FILE_CSV|FILE_COMMON, ",");

   if(h == INVALID_HANDLE)
      h = FileOpen(STR_MEMORY_FILE, FILE_WRITE|FILE_CSV|FILE_COMMON, ",");

   FileSeek(h, 0, SEEK_END);

   FileWrite(h,
      TimeCurrent(),
      fitness,
      m.count,
      m.weights[0], m.weights[1], m.weights[2], m.weights[3], m.weights[4]
   );

   FileClose(h);
}


// ------------------------------
// بارگذاری آرشیو استراتژی‌ها
// ------------------------------
int STR_LoadArchive(datetime &t[], double &fitness[], StrategyModel &models[])
{
   if(!FileIsExist(STR_MEMORY_FILE, FILE_COMMON))
      return 0;

   int h = FileOpen(STR_MEMORY_FILE, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return 0;

   int count = 0;

   while(!FileIsEnding(h) && count < STR_MAX_MEMORY)
   {
      t[count]       = (datetime)FileReadNumber(h);
      fitness[count] = FileReadNumber(h);

      models[count].count = (int)FileReadNumber(h);

      for(int i=0; i<models[count].count; i++)
         models[count].weights[i] = FileReadNumber(h);

      count++;
   }

   FileClose(h);
   return count;
}


// ------------------------------
// بازیابی بهترین استراتژی از حافظه
// ------------------------------
bool STR_RetrieveBest(StrategyModel &best_model)
{
   datetime t[STR_MAX_MEMORY];
   double fitness[STR_MAX_MEMORY];
   StrategyModel models[STR_MAX_MEMORY];

   int count = STR_LoadArchive(t, fitness, models);
   if(count == 0)
      return false;

   int best = 0;
   for(int i=1; i<count; i++)
      if(fitness[i] > fitness[best])
         best = i;

   best_model = models[best];
   return true;
}


// ------------------------------
// چرخهٔ حافظهٔ استراتژی
// ------------------------------
void StrategyMemoryCycle(const StrategyModel &current_model)
{
   double fitness = STR_Fitness(current_model);

   // ذخیرهٔ نسخهٔ فعلی
   STR_SaveSnapshot(current_model, fitness);

   // اگر نسخهٔ بهتر در حافظه وجود دارد → جایگزین کن
   StrategyModel best;
   if(STR_RetrieveBest(best))
   {
      if(STR_Fitness(best) > fitness)
      {
         Print("📚 [CORE-STR-MEM] Better strategy found in memory. Applying...");
         for(int i=0; i<best.count; i++)
            agents[i].confidence = best.weights[i];
      }
   }
}

// ------------------------------------------------------------
// 15) Strategy Intelligence Layer — SKELETON
// ------------------------------------------------------------

// نوع استراتژی
enum ENUM_STR_TYPE
  {
   STR_TREND = 0,
   STR_RANGE,
   STR_STOPHUNT,
   STR_VOLATILITY,
   STR_INSTITUTIONAL,
   STR_HYBRID
  };

// پروفایل هوش استراتژی
struct StrategyIntelligenceProfile
{
   ENUM_STR_TYPE type;
   double        stability;      // پایداری در زمان
   double        robustness;     // مقاومت در رژیم‌های مختلف
   double        forecast_score; // پیش‌بینی عملکرد آینده
   double        risk_level;     // سطح ریسک
};


// 1) تشخیص نوع استراتژی
ENUM_STR_TYPE STRI_DetectType(const StrategyModel &m)
{
   double tr = m.weights[0];
   double rg = m.weights[1];
   double sh = m.weights[2];
   double vol= m.weights[3];
   double inst=m.weights[4];

   if(tr > rg && tr > sh && tr > vol && tr > inst)
      return STR_TREND;

   if(rg > tr && rg > sh && rg > vol && rg > inst)
      return STR_RANGE;

   if(sh > tr && sh > rg && sh > vol && sh > inst)
      return STR_STOPHUNT;

   if(vol > tr && vol > rg && vol > sh && vol > inst)
      return STR_VOLATILITY;

   if(inst > tr && inst > rg && inst > sh && inst > vol)
      return STR_INSTITUTIONAL;

   return STR_HYBRID;
}


// 2) تحلیل پایداری و مقاومت
void STRI_AnalyzeRobustness(const StrategyModel &m,
                            StrategyIntelligenceProfile &p)
{
   double f = STR_Fitness(m);

   p.stability  = MathMin(1.0, MathMax(0.0, f / 50.0));
   p.robustness = 0.5 + 0.5 * p.stability;
}


// 3) پیش‌بینی عملکرد آینده
double STRI_ForecastPerformance(const StrategyModel &m)
{
   double f = STR_Fitness(m);
   return f * 0.8;
}


// 4) برآورد ریسک استراتژی
double STRI_EstimateRisk(const StrategyModel &m)
{
   double risk = 0.0;

   for(int i=0; i<m.count; i++)
      risk += MathAbs(m.weights[i]);

   return MathMin(1.0, risk / 10.0);
}


// 5) ساخت پروفایل کامل هوش استراتژی
void STRI_BuildProfile(const StrategyModel &m,
                       StrategyIntelligenceProfile &p)
{
   p.type           = STRI_DetectType(m);
   p.stability      = 0.0;
   p.robustness     = 0.0;
   p.forecast_score = STRI_ForecastPerformance(m);
   p.risk_level     = STRI_EstimateRisk(m);

   STRI_AnalyzeRobustness(m, p);
}

// 6) پیشنهاد تغییر یا ساخت استراتژی جدید
string STRI_SuggestAction(const StrategyIntelligenceProfile &p)
{
   if(p.forecast_score > 30 && p.risk_level < 0.4)
      return "KEEP_AND_SCALE";

   if(p.forecast_score > 10 && p.risk_level < 0.6)
      return "KEEP";

   if(p.forecast_score < 0 && p.risk_level > 0.7)
      return "REWRITE";

   return "TUNE";
}
// ------------------------------------------------------------
// 16) Strategy Intelligence Memory Layer — IMPLEMENTATION
// ------------------------------------------------------------

#define STRI_MEMORY_FILE "Brain_Core\\StrategyIntelligenceMemory.csv"
#define STRI_MAX_MEMORY  50


// ------------------------------
// ذخیرهٔ پروفایل هوش استراتژی
// ------------------------------
void STRI_SaveProfile(const StrategyIntelligenceProfile &p)
{
   int h = FileOpen(STRI_MEMORY_FILE, FILE_READ|FILE_WRITE|FILE_CSV|FILE_COMMON, ",");

   if(h == INVALID_HANDLE)
      h = FileOpen(STRI_MEMORY_FILE, FILE_WRITE|FILE_CSV|FILE_COMMON, ",");

   FileSeek(h, 0, SEEK_END);

   FileWrite(h,
      TimeCurrent(),
      (int)p.type,
      p.stability,
      p.robustness,
      p.forecast_score,
      p.risk_level
   );

   FileClose(h);
}


// ------------------------------
// بارگذاری آرشیو پروفایل‌ها
// ------------------------------
int STRI_LoadArchive(datetime &t[], StrategyIntelligenceProfile &p[])
{
   if(!FileIsExist(STRI_MEMORY_FILE, FILE_COMMON))
      return 0;

   int h = FileOpen(STRI_MEMORY_FILE, FILE_READ|FILE_CSV|FILE_COMMON, ",");
   if(h == INVALID_HANDLE)
      return 0;

   int count = 0;

   while(!FileIsEnding(h) && count < STRI_MAX_MEMORY)
   {
      t[count] = (datetime)FileReadNumber(h);

      p[count].type           = (ENUM_STR_TYPE)FileReadNumber(h);
      p[count].stability      = FileReadNumber(h);
      p[count].robustness     = FileReadNumber(h);
      p[count].forecast_score = FileReadNumber(h);
      p[count].risk_level     = FileReadNumber(h);

      count++;
   }

   FileClose(h);
   return count;
}


// ------------------------------
// بازیابی بهترین پروفایل هوش استراتژی
// ------------------------------
bool STRI_RetrieveBest(StrategyIntelligenceProfile &best)
{
   datetime t[STRI_MAX_MEMORY];
   StrategyIntelligenceProfile p[STRI_MAX_MEMORY];

   int count = STRI_LoadArchive(t, p);
   if(count == 0)
      return false;

   int best_i = 0;

   for(int i=1; i<count; i++)
   {
      double score_i = p[i].forecast_score - p[i].risk_level;
      double score_b = p[best_i].forecast_score - p[best_i].risk_level;

      if(score_i > score_b)
         best_i = i;
   }

   best = p[best_i];
   return true;
}


// ------------------------------
// چرخهٔ حافظهٔ هوش استراتژی
// ------------------------------
void StrategyIntelligenceMemoryCycle(const StrategyIntelligenceProfile &current)
{
   // 1) ذخیرهٔ پروفایل فعلی
   STRI_SaveProfile(current);

   // 2) بازیابی بهترین پروفایل گذشته
   StrategyIntelligenceProfile best;
   if(STRI_RetrieveBest(best))
   {
      double score_best = best.forecast_score - best.risk_level;
      double score_curr = current.forecast_score - current.risk_level;

      // اگر نسخهٔ بهتر در حافظه وجود دارد → اطلاع بده
      if(score_best > score_curr)
      {
         PrintFormat("📚 [CORE-STRI-MEM] Better intelligence profile found: Type=%d | Forecast=%.2f | Risk=%.2f",
                     best.type, best.forecast_score, best.risk_level);
      }
   }
}
// ------------------------------------------------------------
// 16) Strategy Regime Mapping Layer
// ------------------------------------------------------------
enum ENUM_MARKET_REGIME
{
   REGIME_RANGE = 0,
   REGIME_TREND = 1,
   REGIME_STOP_HUNT = 2,
   REGIME_VOLATILITY = 3
};

ENUM_MARKET_REGIME STRM_MapStrategyToRegime(const StrategyModel &m)
{
   double tr = m.weights[0];
   double rg = m.weights[1];
   double sh = m.weights[2];
   double vol= m.weights[3];
   double inst=m.weights[4];

   if(tr > rg && tr > sh && tr > vol && tr > inst)
      return REGIME_TREND;

   if(rg > tr && rg > sh && rg > vol && rg > inst)
      return REGIME_RANGE;

   if(sh > tr && sh > rg && sh > vol && sh > inst)
      return REGIME_STOP_HUNT;

   if(vol > tr && vol > rg && vol > sh && vol > inst)
      return REGIME_VOLATILITY;

   return REGIME_RANGE;
}
double STRM_EvaluateFit(const StrategyModel &m, ENUM_MARKET_REGIME regime)
{
   switch(regime)
   {
      case REGIME_TREND:       return m.weights[0];
      case REGIME_RANGE:       return m.weights[1];
      case REGIME_STOP_HUNT:   return m.weights[2];
      case REGIME_VOLATILITY:  return m.weights[3];
      default:                 return m.weights[1];
   }
}
struct StrategyRegimeProfile
{
   ENUM_MARKET_REGIME mapped_regime;
   double fit_score;
};

void STRM_BuildRegimeProfile(const StrategyModel &m,
                             ENUM_MARKET_REGIME current_regime,
                             StrategyRegimeProfile &p)
{
   p.mapped_regime = STRM_MapStrategyToRegime(m);
   p.fit_score     = STRM_EvaluateFit(m, current_regime);
}
void StrategyRegimeMappingCycle(const StrategyModel &m,
                                ENUM_MARKET_REGIME current_regime)
{
   StrategyRegimeProfile p;
   STRM_BuildRegimeProfile(m, current_regime, p);

   PrintFormat("🗺️ [CORE-STRM] Strategy mapped to regime=%d | Fit=%.2f",
               p.mapped_regime, p.fit_score);
}
// ------------------------------------------------------------
// 17) Strategy Meta-Evolution Layer — IMPLEMENTATION
// ------------------------------------------------------------

#define META_POP 10


// ------------------------------
// Meta-Genome (چندلایه)
// ------------------------------
struct MetaGenome
{
   StrategyModel model;
   StrategyIntelligenceProfile intel;
   StrategyRegimeProfile regime;
   double fusion_weights[5];
   double fitness;
};


// ------------------------------
// Meta-Mutation
// ------------------------------
void META_Mutate(MetaGenome &g)
{
   double rate = 0.1;

   // جهش استراتژی
   for(int i=0; i<g.model.count; i++)
      g.model.weights[i] += (MathRand()/32767.0 - 0.5) * rate;

   // جهش وزن‌های Fusion
   for(int i=0; i<5; i++)
      g.fusion_weights[i] += (MathRand()/32767.0 - 0.5) * rate;
}


// ------------------------------
// Meta-Crossover
// ------------------------------
MetaGenome META_Crossover(const MetaGenome &a, const MetaGenome &b)
{
   MetaGenome c;

   c.model.count = a.model.count;

   for(int i=0; i<c.model.count; i++)
      c.model.weights[i] = (a.model.weights[i] + b.model.weights[i]) / 2.0;

   for(int i=0; i<5; i++)
      c.fusion_weights[i] = (a.fusion_weights[i] + b.fusion_weights[i]) / 2.0;

   return c;
}


// ------------------------------
// Meta-Fitness
// ------------------------------
double META_Fitness(const MetaGenome &g)
{
   double f1 = STR_Fitness(g.model);
   double f2 = g.intel.forecast_score - g.intel.risk_level;
   double f3 = g.regime.fit_score;

   return 0.5*f1 + 0.3*f2 + 0.2*f3;
}


// ------------------------------
// Meta-Evolution Cycle
// ------------------------------
void MetaEvolutionCycle()
{
   MetaGenome pop[META_POP];

   // 1) جمعیت اولیه از Agents
   for(int i=0; i<META_POP; i++)
   {
      pop[i].model.count = 5;

      for(int j=0; j<5; j++)
         pop[i].model.weights[j] = agents[j].confidence;

      // ساخت پروفایل هوش
      STRI_BuildProfile(pop[i].model, pop[i].intel);

      // ساخت پروفایل رژیم
      ENUM_MARKET_REGIME regime = DetectMarketRegimeFromHistory();
      STRM_BuildRegimeProfile(pop[i].model, regime, pop[i].regime);

      // وزن‌های Fusion
      pop[i].fusion_weights[0] = 0.25;
      pop[i].fusion_weights[1] = 0.25;
      pop[i].fusion_weights[2] = 0.15;
      pop[i].fusion_weights[3] = 0.15;
      pop[i].fusion_weights[4] = 0.20;

      // جهش اولیه
      META_Mutate(pop[i]);

      pop[i].fitness = META_Fitness(pop[i]);
   }

   // 2) انتخاب بهترین
   int best = 0;
   for(int i=1; i<META_POP; i++)
      if(pop[i].fitness > pop[best].fitness)
         best = i;

   // 3) اعمال بهترین نسخه به core
   for(int i=0; i<5; i++)
      agents[i].confidence = pop[best].model.weights[i];

   Print("🧬 [CORE-META-EVO] Meta-evolution completed.");
}
// ------------------------------------------------------------
// 18) Strategy Meta-Fusion Layer — IMPLEMENTATION
// ------------------------------------------------------------


// ------------------------------
// 1) ساخت بردار چندلایه
// ------------------------------
struct MetaFusionVector
{
   double strategy_score;
   double intelligence_score;
   double memory_score;
   double regime_score;
   double fusion_score;
   double meta_evo_score;
};

void MF_BuildVector(const StrategyModel &m,
                    const StrategyIntelligenceProfile &p,
                    const StrategyRegimeProfile &rp,
                    const FusionBrainOutput &fusion,
                    MetaFusionVector &v)
{
   v.strategy_score     = STR_EvaluateStrategy(m);
   v.intelligence_score = p.forecast_score - p.risk_level;
   v.memory_score       = p.stability * 0.5 + p.robustness * 0.5;
   v.regime_score       = rp.fit_score;
   v.fusion_score       = (fusion.rl_score + fusion.agent_score) / 2.0;
   v.meta_evo_score     = (v.strategy_score + v.intelligence_score + v.regime_score) / 3.0;
}

// ------------------------------------------------------------
// ?) Strategy Risk Engine                             جای این تابع بعدا پرسیده شود
// ------------------------------------------------------------
double SRE_StrategyRisk(const StrategyModel &m)
{
   double risk = 0.0;

   for(int i=0; i<m.count; i++)
      risk += MathAbs(m.weights[i]);

   return MathMin(1.0, risk / 10.0);
}

double SRE_IntelligenceRisk(const StrategyIntelligenceProfile &p)
{
   return MathMin(1.0, p.risk_level + (1.0 - p.stability));
}

double SRE_RegimeRisk(const StrategyRegimeProfile &rp)
{
   return MathMin(1.0, 1.0 - rp.fit_score);
}
double SRE_FusionRisk(const FusionBrainOutput &fusion)
{
   double avg = (fusion.rl_score + fusion.agent_score + fusion.bre_score) / 3.0;
   return MathMin(1.0, MathAbs(avg));
}
double SRE_MetaEvolutionRisk(const MetaFusionVector &v)
{
   return MathMin(1.0, MathAbs(v.meta_evo_score));
}
double SRE_FinalRiskScore(double sr, double ir, double rr, double fr, double mr)
{
   return 0.25*sr + 0.20*ir + 0.20*rr + 0.20*fr + 0.15*mr;
}
double StrategyRiskEngine(const StrategyModel &m,
                          const StrategyIntelligenceProfile &p,
                          const StrategyRegimeProfile &rp,
                          const FusionBrainOutput &fusion,
                          const MetaFusionVector &v)
{
   double sr = SRE_StrategyRisk(m);
   double ir = SRE_IntelligenceRisk(p);
   double rr = SRE_RegimeRisk(rp);
   double fr = SRE_FusionRisk(fusion);
   double mr = SRE_MetaEvolutionRisk(v);

   return SRE_FinalRiskScore(sr, ir, rr, fr, mr);
}
// ------------------------------------------------------------
// ------------------------------------------------------------
string MetaFusion(const MetaFusionVector &v, double risk)
{
   double ws, wi, wm, wr, wf, we;
   MF_AdaptiveWeights(v, ws, wi, wm, wr, wf, we);

   double score = MF_WeightedCombine(v, ws, wi, wm, wr, wf, we);

   // اعمال ریسک
   score -= risk * 0.4;

   if(score > 0.25) return "LONG";
   if(score < -0.25) return "SHORT";
   return "SKIP";
}
// ------------------------------------------------------------

// ------------------------------------------------------------
// ؟) Strategy Governance Layer           جای درست بعدا پرسیده شود
// ------------------------------------------------------------
bool GOV_CheckBehaviorLimits(const StrategyModel &m)
{
   for(int i=0; i<m.count; i++)
      if(MathAbs(m.weights[i]) > 3.0)
         return false;

   return true;
}

bool GOV_CheckRiskBoundaries(double risk_score)
{
   return (risk_score < 0.75);
}

bool GOV_CheckEvolutionSafety(const MetaFusionVector &v)
{
   if(MathAbs(v.meta_evo_score) > 1.5)
      return false;

   return true;
}

bool GOV_CheckFusionConstraints(double fusion_score)
{
   return (fusion_score > -1.0 && fusion_score < 1.0);
}

bool GOV_SanityCheck(const string &decision, double confidence)
{
   if(confidence > 1.0 || confidence < 0.0)
      return false;

   if(decision != "LONG" && decision != "SHORT" && decision != "SKIP")
      return false;

   return true;
}

bool GovernanceCycle(const StrategyModel &m,
                     double risk_score,
                     const MetaFusionVector &v,
                     double fusion_score,
                     const string &decision,
                     double confidence)
{
   if(!GOV_CheckBehaviorLimits(m))
   {
      Print("🚫 [GOV] Behavior limit violated.");
      return false;
   }

   if(!GOV_CheckRiskBoundaries(risk_score))
   {
      Print("🚫 [GOV] Risk boundary violated.");
      return false;
   }

   if(!GOV_CheckEvolutionSafety(v))
   {
      Print("🚫 [GOV] Evolution safety violated.");
      return false;
   }

   if(!GOV_CheckFusionConstraints(fusion_score))
   {
      Print("🚫 [GOV] Fusion constraint violated.");
      return false;
   }

   if(!GOV_SanityCheck(decision, confidence))
   {
      Print("🚫 [GOV] Decision sanity check failed.");
      return false;
   }

   return true;
}

// ------------------------------------------------------------
// ؟) Strategy Safety Layer
// ------------------------------------------------------------
bool SAFE_CheckHardRisk(double risk)
{
   return (risk < 0.90);
}

bool SAFE_CircuitBreaker(double daily_loss, double max_loss)
{
   return (daily_loss < max_loss);
}
bool SAFE_EmergencyMode(double risk, double volatility)
{
   return (risk > 0.75 || volatility > 2.0);
}
bool SAFE_KillSwitch(double risk, double meta_evo_score)
{
   if(risk > 0.95) return true;
   if(MathAbs(meta_evo_score) > 2.0) return true;
   return false;
}
int SafetyCycle(double risk,
                double daily_loss,
                double max_loss,
                double volatility,
                const MetaFusionVector &v)
{
   // 0 = OK
   // 1 = EMERGENCY MODE
   // 2 = CIRCUIT BREAKER
   // 3 = KILL SWITCH

   if(SAFE_KillSwitch(risk, v.meta_evo_score))
   {
      Print("💀 [SAFETY] Kill-Switch activated.");
      return 3;
   }

   if(!SAFE_CircuitBreaker(daily_loss, max_loss))
   {
      Print("⛔ [SAFETY] Circuit Breaker triggered.");
      return 2;
   }

   if(SAFE_EmergencyMode(risk, volatility))
   {
      Print("🚨 [SAFETY] Emergency Mode activated.");
      return 1;
   }

   if(!SAFE_CheckHardRisk(risk))
   {
      Print("⚠️ [SAFETY] Hard risk limit violated.");
      return 1;
   }

   return 0;
}
// ------------------------------------------------------------
// ؟) Strategy Execution Engine
// ------------------------------------------------------------
double EXE_PositionSize(double risk, double confidence)
{
   double base = 0.01; // 1% risk baseline

   double adj = confidence * (1.0 - risk);

   return MathMax(0.0, MathMin(0.05, base + adj * 0.02));
}
void EXE_GenerateSLTP(ENUM_MARKET_REGIME regime,
                      double &sl, double &tp)
{
   switch(regime)
   {
      case REGIME_TREND:
         sl = 1.5;
         tp = 3.0;
         break;

      case REGIME_RANGE:
         sl = 1.0;
         tp = 1.2;
         break;

      case REGIME_STOP_HUNT:
         sl = 2.0;
         tp = 2.5;
         break;

      case REGIME_VOLATILITY:
         sl = 3.0;
         tp = 4.0;
         break;

      default:
         sl = 1.0;
         tp = 1.0;
   }
}

struct ExecutionOrder
{
   string action;
   double lot;
   double sl;
   double tp;
};

void EXE_BuildOrder(const string &decision,
                    double lot,
                    double sl,
                    double tp,
                    ExecutionOrder &o)
{
   o.action = decision;
   o.lot    = lot;
   o.sl     = sl;
   o.tp     = tp;
}

bool EXE_Validate(const ExecutionOrder &o)
{
   if(o.action == "SKIP") return false;
   if(o.lot <= 0.0) return false;
   if(o.sl <= 0.0 || o.tp <= 0.0) return false;

   return true;
}

bool EXE_Dispatch(const ExecutionOrder &o)
{
   return true;
}

void EXE_Monitor()
{
}

bool StrategyExecutionEngine(const string &decision,
                             double confidence,
                             double risk,
                             ENUM_MARKET_REGIME regime)
{
   // 1) حجم معامله
   double lot = EXE_PositionSize(risk, confidence);

   // 2) SL/TP
   double sl, tp;
   EXE_GenerateSLTP(regime, sl, tp);

   // 3) ساخت سفارش
   ExecutionOrder o;
   EXE_BuildOrder(decision, lot, sl, tp, o);

   // 4) اعتبارسنجی
   if(!EXE_Validate(o))
   {
      Print("🚫 [EXEC] Order validation failed.");
      return false;
   }

   // 5) ارسال
   if(!EXE_Dispatch(o))
   {
      Print("⚠️ [EXEC] Dispatch failed.");
      return false;
   }

   Print("✅ [EXEC] Order executed successfully.");
   return true;
}
// ------------------------------------------------------------
// ؟) Strategy Consciousness Layer        لایه  آگاهی
// ------------------------------------------------------------
struct ConsciousState
{
   double decision_score;
   double risk_score;
   double regime_fit;
   double emotional_bias;
   double consistency;
};

void SelfObservation(ConsciousState &c,
                     const MetaFusionVector &v,
                     double risk,
                     const StrategyRegimeProfile &rp)
{
   c.decision_score = v.strategy_score;
   c.risk_score     = risk;
   c.regime_fit     = rp.fit_score;
   c.emotional_bias = v.memory_score - v.intelligence_score;
   c.consistency    = 1.0 - MathAbs(v.meta_evo_score);
}

string SelfExplanation(const ConsciousState &c)
{
   string reason = "";

   if(c.regime_fit > 0.6)
      reason += "Regime alignment strong. ";

   if(c.risk_score < 0.4)
      reason += "Risk acceptable. ";

   if(c.consistency > 0.5)
      reason += "Model stable. ";

   if(c.emotional_bias > 0.3)
      reason += "Memory bias detected. ";

   return reason;
}

void SelfCorrection(ConsciousState &c, MetaFusionVector &v)
{
   if(c.emotional_bias > 0.3)
      v.memory_score *= 0.8;

   if(c.risk_score > 0.7)
      v.strategy_score *= 0.7;

   if(c.consistency < 0.3)
      v.meta_evo_score *= 0.5;
}

double SelfProjection(const ConsciousState &c)
{
   return
      0.4 * c.consistency +
      0.3 * (1.0 - c.risk_score) +
      0.3 * c.regime_fit;
}

void ConsciousnessCycle(MetaFusionVector &v,
                        const StrategyRegimeProfile &rp,
                        double risk)
{
   ConsciousState c;

   // 1) مشاهدهٔ خود
   SelfObservation(c, v, risk, rp);

   // 2) توضیح تصمیم
   string reason = SelfExplanation(c);

   // 3) اصلاح خود
   SelfCorrection(c, v);

   // 4) پیش‌بینی آینده
   double projection = SelfProjection(c);

   PrintFormat("🧠 [CONSCIOUSNESS] Reason=%s | Projection=%.2f",
               reason, projection);
}






// ------------------------------------------------------------
// ؟) Strategy Analytics Layer
// ------------------------------------------------------------

//(عملکرد کلی سیستم)
struct AnalyticsPerformance
{
   double winrate;
   double avg_r;
   double max_drawdown;
   double expectancy;
};
void ANA_PerformanceMetrics(AnalyticsPerformance &p)
{
   TradeHistory hist[];
   if(!LoadTradeHistory(hist))
   {
      p.winrate = 0.0;
      p.avg_r = 0.0;
      p.max_drawdown = 0.0;
      p.expectancy = 0.0;
      return;
   }

   int wins = 0;
   double total_r = 0;
   double max_dd = 0;
   double peak = 0;

   for(int i=0; i<ArraySize(hist); i++)
   {
      if(hist[i].r > 0) wins++;
      total_r += hist[i].r;

      peak = MathMax(peak, hist[i].equity);
      max_dd = MathMax(max_dd, peak - hist[i].equity);
   }

   p.winrate = double(wins) / ArraySize(hist);
   p.avg_r = total_r / ArraySize(hist);
   p.max_drawdown = max_dd;
   p.expectancy = p.avg_r * (p.winrate - (1 - p.winrate));
}

//(عملکرد استراتژی در چندلایه)
struct AnalyticsStrategy
{
   double strategy_score;
   double intelligence_score;
   double memory_score;
   double regime_fit;
   double meta_evo_score;
};
void ANA_StrategyMetrics(const MetaFusionVector &v,
                         const StrategyRegimeProfile &rp,
                         AnalyticsStrategy &s)
{
   s.strategy_score     = v.strategy_score;
   s.intelligence_score = v.intelligence_score;
   s.memory_score       = v.memory_score;
   s.regime_fit         = rp.fit_score;
   s.meta_evo_score     = v.meta_evo_score;
}
//(ریسک چندلایه)
struct AnalyticsRisk
{
   double risk_score;
   double fusion_risk;
   double regime_risk;
   double evolution_risk;
};
void ANA_RiskMetrics(double risk,
                     const FusionBrainOutput &fusion,
                     const StrategyRegimeProfile &rp,
                     const MetaFusionVector &v,
                     AnalyticsRisk &r)
{
   r.risk_score = risk;
   r.fusion_risk = MathAbs((fusion.rl_score + fusion.agent_score) / 2.0);
   r.regime_risk = 1.0 - rp.fit_score;
   r.evolution_risk = MathAbs(v.meta_evo_score);
}
//(تحلیل رفتار سیستم در رژیم‌های مختلف)
struct AnalyticsRegime
{
   int trend_trades;
   int range_trades;
   int stophunt_trades;
   int volatility_trades;
};
void ANA_RegimeMetrics(AnalyticsRegime &r)
{
   TradeHistory hist[];
   LoadTradeHistory(hist);

   for(int i=0; i<ArraySize(hist); i++)
   {
      switch(hist[i].regime)
      {
         case REGIME_TREND:       r.trend_trades++; break;
         case REGIME_RANGE:       r.range_trades++; break;
         case REGIME_STOP_HUNT:   r.stophunt_trades++; break;
         case REGIME_VOLATILITY:  r.volatility_trades++; break;
      }
   }
}
//(تشخیص رفتارهای غیرعادی)
bool ANA_AnomalyDetection(const AnalyticsPerformance &p,
                          const AnalyticsRisk &r)
{
   if(p.max_drawdown > 0.25) return true;
   if(r.risk_score > 0.85) return true;
   if(r.evolution_risk > 1.5) return true;

   return false;
}
//(تولید گزارش کامل)
void AnalyticsCycle(const MetaFusionVector &v,
                    const StrategyRegimeProfile &rp,
                    double risk,
                    const FusionBrainOutput &fusion)
{
   AnalyticsPerformance perf;
   ANA_PerformanceMetrics(perf);

   AnalyticsStrategy strat;
   ANA_StrategyMetrics(v, rp, strat);

   AnalyticsRisk r;
   ANA_RiskMetrics(risk, fusion, rp, v, r);

   AnalyticsRegime reg;
   ANA_RegimeMetrics(reg);

   bool anomaly = ANA_AnomalyDetection(perf, r);

   int h = FileOpen("Brain_Core\\Analytics_Report.txt",
                    FILE_WRITE|FILE_TXT|FILE_COMMON);

   FileWrite(h, "=== CORE ANALYTICS REPORT ===");
   FileWrite(h, "Winrate:", perf.winrate);
   FileWrite(h, "Expectancy:", perf.expectancy);
   FileWrite(h, "Max DD:", perf.max_drawdown);
   FileWrite(h, "Strategy Score:", strat.strategy_score);
   FileWrite(h, "Intelligence Score:", strat.intelligence_score);
   FileWrite(h, "Memory Score:", strat.memory_score);
   FileWrite(h, "Regime Fit:", strat.regime_fit);
   FileWrite(h, "Meta-Evo Score:", strat.meta_evo_score);
   FileWrite(h, "Risk Score:", r.risk_score);
   FileWrite(h, "Fusion Risk:", r.fusion_risk);
   FileWrite(h, "Regime Risk:", r.regime_risk);
   FileWrite(h, "Evolution Risk:", r.evolution_risk);
   FileWrite(h, "Trend Trades:", reg.trend_trades);
   FileWrite(h, "Range Trades:", reg.range_trades);
   FileWrite(h, "StopHunt Trades:", reg.stophunt_trades);
   FileWrite(h, "Volatility Trades:", reg.volatility_trades);
   FileWrite(h, "Anomaly:", anomaly);

   FileClose(h);

   Print("📊 [CORE-ANALYTICS] Report generated.");
}
// ------------------------------------------------------------
// ؟) Visualization Layer
// ------------------------------------------------------------
void VIS_CorePanel(const MetaFusionVector &v,
                   double risk,
                   ENUM_MARKET_REGIME regime)
{
   string txt;
   txt = "=== CORE DASHBOARD ===\n";
   txt += StringFormat("Strategy Score: %.2f\n", v.strategy_score);
   txt += StringFormat("Intelligence: %.2f\n", v.intelligence_score);
   txt += StringFormat("Memory: %.2f\n", v.memory_score);
   txt += StringFormat("Regime Fit: %.2f\n", v.regime_score);
   txt += StringFormat("Meta-Evo: %.2f\n", v.meta_evo_score);
   txt += StringFormat("Risk: %.2f\n", risk);
   txt += StringFormat("Regime: %d\n", regime);

   DrawTextPanel("CORE_DASHBOARD", txt, 10, 10, clrWhite);
}
void VIS_RiskGauge(double risk)
{
   int color = clrLime;
   if(risk > 0.5) color = clrYellow;
   if(risk > 0.75) color = clrRed;

   DrawBar("RISK_GAUGE", 10, 150, risk, color);
}

void VIS_RegimeOverlay(ENUM_MARKET_REGIME regime)
{
   color c = clrNONE;

   if(regime == REGIME_TREND)      c = clrBlue;
   if(regime == REGIME_RANGE)      c = clrGray;
   if(regime == REGIME_STOP_HUNT)  c = clrOrange;
   if(regime == REGIME_VOLATILITY) c = clrPurple;

   DrawBackground("REGIME_BG", c, 30);
}
void VIS_MetaFusionHeatmap(const MetaFusionVector &v)
{
   DrawHeat("MF_STRATEGY",     10, 250, v.strategy_score);
   DrawHeat("MF_INTELLIGENCE", 10, 270, v.intelligence_score);
   DrawHeat("MF_MEMORY",       10, 290, v.memory_score);
   DrawHeat("MF_REGIME",       10, 310, v.regime_score);
   DrawHeat("MF_FUSION",       10, 330, v.fusion_score);
   DrawHeat("MF_META",         10, 350, v.meta_evo_score);
}
void VIS_IntelligenceRadar(const StrategyIntelligenceProfile &p)
{
   double values[5];
   values[0] = p.stability;
   values[1] = p.robustness;
   values[2] = p.forecast_score;
   values[3] = 1.0 - p.risk_level;
   values[4] = (p.stability + p.robustness) / 2.0;

   DrawRadar("INTEL_RADAR", 200, 200, values, 5);
}
void VisualizationCycle(const MetaFusionVector &v,
                        const StrategyIntelligenceProfile &p,
                        const StrategyRegimeProfile &rp,
                        double risk)
{
   VIS_CorePanel(v, risk, rp.mapped_regime);
   VIS_RiskGauge(risk);
   VIS_RegimeOverlay(rp.mapped_regime);
   VIS_MetaFusionHeatmap(v);
   VIS_IntelligenceRadar(p);
}

// ------------------------------------------------------------
// 17) Strategy Autonomy Layer
// ------------------------------------------------------------
enum ENUM_AUTONOMY_STATE
{
   AUT_IDLE = 0,
   AUT_TRADE = 1,
   AUT_LEARN = 2,
   AUT_ANALYZE = 3,
   AUT_OBSERVE = 4,
   AUT_SAFE_MODE = 5
};

ENUM_AUTONOMY_STATE AUT_Scheduler(datetime now)
{
   int hour = TimeHour(now);

   if(hour >= 0 && hour < 3)   return AUT_ANALYZE;
   if(hour >= 3 && hour < 8)   return AUT_LEARN;
   if(hour >= 8 && hour < 16)  return AUT_TRADE;
   if(hour >= 16 && hour < 20) return AUT_OBSERVE;

   return AUT_IDLE;
}

ENUM_AUTONOMY_STATE AUT_Decide(double risk,
                               bool anomaly,
                               int safety_state,
                               ENUM_AUTONOMY_STATE scheduled)
{
   if(safety_state == 3) return AUT_SAFE_MODE;
   if(safety_state == 2) return AUT_SAFE_MODE;
   if(safety_state == 1) return AUT_OBSERVE;

   if(risk > 0.8) return AUT_OBSERVE;
   if(anomaly)    return AUT_ANALYZE;

   return scheduled;
}

void AUT_LearningCycle()
{
   MetaEvolutionCycle();
   Print("🧠 [AUTONOMY] Learning cycle completed.");
}

void AUT_ExecuteState(ENUM_AUTONOMY_STATE st,
                      const NotebookRecord &rec)
{
   switch(st)
   {
      case AUT_TRADE:
         Core_GetDecision(rec);
         break;

      case AUT_LEARN:
         AUT_LearningCycle();
         break;

      case AUT_ANALYZE:
         AnalyticsCycle(last_v, last_rp, last_risk, last_fusion);
         break;

      case AUT_OBSERVE:
         Print("👁 [AUTONOMY] Observing market...");
         break;

      case AUT_SAFE_MODE:
         Print("🛑 [AUTONOMY] SAFE MODE active. No actions allowed.");
         break;

      default:
         Print("⏸ [AUTONOMY] Idle.");
   }
}

void AutonomyCycle(const NotebookRecord &rec,
                   const MetaFusionVector &v,
                   const StrategyRegimeProfile &rp,
                   double risk,
                   bool anomaly,
                   int safety_state)
{
   datetime now = TimeCurrent();
   ENUM_AUTONOMY_STATE scheduled = AUT_Scheduler(now);
   ENUM_AUTONOMY_STATE final_state = AUT_Decide(risk, anomaly, safety_state, scheduled);
   AUT_ExecuteState(final_state, rec);
}
// ------------------------------------------------------------
// ؟) Multi‑Agent Ecosystem
// ------------------------------------------------------------
struct AgentCore
{
   StrategyModel model;
   StrategyIntelligenceProfile intel;
   StrategyRegimeProfile regime;
   MetaFusionVector fusion_vec;
   double fitness;
};

#define AGENT_POP 5

AgentCore agents_pop[AGENT_POP];

int AGENT_Competition()
{
   int best = 0;

   for(int i=1; i<AGENT_POP; i++)
      if(agents_pop[i].fitness > agents_pop[best].fitness)
         best = i;

   return best;
}

void AGENT_Cooperation(int best)
{
   for(int i=0; i<AGENT_POP; i++)
   {
      if(i == best) continue;

      for(int j=0; j<agents_pop[i].model.count; j++)
      {
         agents_pop[i].model.weights[j] =
            0.7 * agents_pop[i].model.weights[j] +
            0.3 * agents_pop[best].model.weights[j];
      }
   }
}

double AGENT_CollectiveFusion()
{
   double sum = 0;

   for(int i=0; i<AGENT_POP; i++)
      sum += agents_pop[i].fusion_vec.strategy_score;

   return sum / AGENT_POP;
}

void EcosystemCycle()
{
   // 1) محاسبه Fitness برای هر Agent
   for(int i=0; i<AGENT_POP; i++)
      agents_pop[i].fitness = META_Fitness(agents_pop[i]);

   // 2) انتخاب بهترین Agent
   int best = AGENT_Competition();

   PrintFormat("🏆 [ECO] Best agent: %d | Fitness=%.2f",
               best, agents_pop[best].fitness);

   // 3) همکاری (Knowledge Sharing)
   AGENT_Cooperation(best);

   // 4) فیوژن جمعی
   double eco_fusion = AGENT_CollectiveFusion();

   PrintFormat("🤝 [ECO] Collective Fusion Score: %.2f", eco_fusion);
}

// ------------------------------------------------------------
// ؟) Strategy Swarm‑Intelligence Layer
// ------------------------------------------------------------

struct SwarmAgent
{
   double bias;
   double sensitivity;
   double memory;
   double signal;
   double weight;
};

#define SWARM_SIZE 50
SwarmAgent swarm[SWARM_SIZE];

double SWARM_Alignment(int i)
{
   double sum = 0;
   for(int j=0; j<SWARM_SIZE; j++)
      if(j != i)
         sum += swarm[j].signal;

   return sum / (SWARM_SIZE - 1);
}

double SWARM_Cohesion(int i)
{
   double avg = 0;
   for(int j=0; j<SWARM_SIZE; j++)
      avg += swarm[j].bias;

   avg /= SWARM_SIZE;

   return avg - swarm[i].bias;
}

double SWARM_Separation(int i)
{
   double sep = 0;
   for(int j=0; j<SWARM_SIZE; j++)
      if(j != i)
         sep += (swarm[i].signal - swarm[j].signal);

   return sep / (SWARM_SIZE - 1);
}

double SWARM_Interaction(int i)
{
   double a = SWARM_Alignment(i);
   double c = SWARM_Cohesion(i);
   double s = SWARM_Separation(i);

   return 0.4*a + 0.4*c - 0.2*s;
}

void SWARM_Emergence()
{
   for(int i=0; i<SWARM_SIZE; i++)
   {
      double inter = SWARM_Interaction(i);

      swarm[i].signal =
         0.6 * swarm[i].signal +
         0.3 * inter +
         0.1 * swarm[i].memory;
   }
}

double SWARM_Consensus()
{
   double sum = 0;
   for(int i=0; i<SWARM_SIZE; i++)
      sum += swarm[i].signal * swarm[i].weight;

   return sum / SWARM_SIZE;
}

double SwarmCycle()
{
   SWARM_Emergence();
   return SWARM_Consensus();
}

// ------------------------------------------------------------
// ؟) Strategy Collective‑Supermind
// ------------------------------------------------------------
struct SupermindNode
{
   MetaFusionVector fusion;
   double influence;
   double energy;
   double trust;
};

#define SUPERMIND_NODES 12
double supermind_graph[SUPERMIND_NODES][SUPERMIND_NODES];
SupermindNode supermind_nodes[SUPERMIND_NODES];

void SUP_Propagate()
{
   for(int i=0; i<SUPERMIND_NODES; i++)
   {
      double sum = 0;

      for(int j=0; j<SUPERMIND_NODES; j++)
         sum += supermind_graph[i][j] * supermind_nodes[j].fusion.strategy_score;

      supermind_nodes[i].energy =
         0.7 * supermind_nodes[i].energy +
         0.3 * sum;
   }
}

double SUP_Consensus()
{
   double sum = 0;
   double w   = 0;

   for(int i=0; i<SUPERMIND_NODES; i++)
   {
      sum += supermind_nodes[i].energy * supermind_nodes[i].trust;
      w   += supermind_nodes[i].trust;
   }

   return sum / w;
}

void SUP_Plasticity()
{
   for(int i=0; i<SUPERMIND_NODES; i++)
   {
      for(int j=0; j<SUPERMIND_NODES; j++)
      {
         double delta = 0.01 * (supermind_nodes[i].energy - supermind_nodes[j].energy);
         supermind_graph[i][j] += delta;
      }
   }
}

void SUP_SelfRepair()
{
   for(int i=0; i<SUPERMIND_NODES; i++)
   {
      if(supermind_nodes[i].energy < -1.0)
      {
         supermind_nodes[i].energy = 0;
         supermind_nodes[i].trust  = 0.5;
      }
   }
}

double SupermindCycle()
{
   SUP_Propagate();
   SUP_Plasticity();
   SUP_SelfRepair();
   return SUP_Consensus();
}

// ------------------------------------------------------------
// ؟) Strategy Identity Layer
// ------------------------------------------------------------

struct IdentityDNA
{
   double aggression;     // میزان تهاجمی بودن
   double patience;       // میزان صبر
   double adaptability;   // میزان سازگاری
   double discipline;     // میزان پایبندی به قوانین
   double intuition;      // میزان شهود
};

struct IdentityTraits
{
   double risk_tolerance;
   double trend_affinity;
   double range_affinity;
   double volatility_affinity;
   double reversal_affinity;
};

string IdentityStyle(const IdentityTraits &t)
{
   if(t.trend_affinity > 0.6) return "Trend-Follower";
   if(t.range_affinity > 0.6) return "Range-Trader";
   if(t.volatility_affinity > 0.6) return "Volatility-Hunter";
   if(t.reversal_affinity > 0.6) return "Reversal-Sniper";

   return "Hybrid-Strategist";
}

double IdentitySignature(const IdentityDNA &dna,
                         const IdentityTraits &traits)
{
   return
      0.3 * dna.aggression +
      0.2 * dna.patience +
      0.2 * dna.adaptability +
      0.2 * traits.risk_tolerance +
      0.1 * traits.volatility_affinity;
}

void IdentityEvolution(IdentityDNA &dna,
                       const IdentityTraits &traits)
{
   dna.adaptability += 0.01 * (traits.volatility_affinity - 0.5);
   dna.discipline   += 0.01 * (0.5 - traits.risk_tolerance);
}

void IdentityCycle(IdentityDNA &dna,
                   IdentityTraits &traits)
{
   string style = IdentityStyle(traits);
   double sig   = IdentitySignature(dna, traits);

   IdentityEvolution(dna, traits);

   PrintFormat("🧬 [IDENTITY] Style=%s | Signature=%.3f",
               style, sig);
}

// ------------------------------------------------------------
// ؟) Strategy Soul Layer
// ------------------------------------------------------------
struct SoulCore
{
   double essence;      // جوهرهٔ وجودی
   double signature;    // امضای روح
   double alignment;    // هماهنگی با ارزش‌ها
};

struct SoulValues
{
   double safety;
   double consistency;
   double adaptability;
   double clarity;
   double integrity;
};

struct SoulPurpose
{
   double longevity;     // بقا
   double mastery;       // تسلط
   double stability;     // پایداری
   double growth;        // رشد
};

struct SoulMemory
{
   double last_success;
   double last_failure;
   double long_term_bias;
   double emotional_weight;
};

double SoulContinuity(const SoulCore &s,
                      const SoulValues &v,
                      const SoulPurpose &p)
{
   return
      0.4 * s.essence +
      0.2 * v.integrity +
      0.2 * p.longevity +
      0.2 * s.alignment;
}

void SoulCycle(SoulCore &s,
               SoulValues &v,
               SoulPurpose &p,
               SoulMemory &m)
{
   // 1) به‌روزرسانی جوهره
   s.essence =
      0.6 * s.essence +
      0.2 * m.last_success -
      0.2 * m.last_failure;

   // 2) هماهنگی با ارزش‌ها
   s.alignment =
      0.5 * v.integrity +
      0.3 * v.consistency +
      0.2 * v.clarity;

   // 3) امضای روح
   s.signature =
      0.5 * s.essence +
      0.3 * p.mastery +
      0.2 * m.long_term_bias;

   // 4) پیوستگی
   double cont = SoulContinuity(s, v, p);

   PrintFormat("✨ [SOUL] Essence=%.3f | Signature=%.3f | Continuity=%.3f",
               s.essence, s.signature, cont);
}
// ------------------------------------------------------------
// ؟) Contracts
// ------------------------------------------------------------
enum ENUM_EVENT_TYPE
{
   EV_RISK_SCORE,
   EV_SAFETY_STATE,
   EV_MODE_CHANGE,
   EV_COLLECTIVE_OPINION,
   EV_IDENTITY_STATE,
   EV_SOUL_STATE,
   EV_CONSCIOUS_REFLECTION,
   EV_DECISION_MADE,
   EV_ANOMALY_DETECTED,
   EV_EVOLUTION_STEP
};

struct CoreEvent
{
   ENUM_EVENT_TYPE type;
   string          source;
   double          v1;
   double          v2;
   double          v3;
   string          s1;
};

// Event emission helper
void Core_EmitEvent(const CoreEvent &ev)
{
   BusMessage msg;
   msg.type = ev.type;
   msg.source = ev.source;
   msg.v1 = ev.v1;
   msg.v2 = ev.v2;
   msg.v3 = ev.v3;
   msg.s1 = ev.s1;
   msg.ts = TimeCurrent();
   msg.priority = 5;
   msg.module = -1;
   Bus_Publish(msg);
}

void Core_EmitRuntimeEvents(double risk_total,
                            double risk_regime,
                            double risk_fusion,
                            int safety_state,
                            int mode,
                            double consensus_score,
                            double consensus_conf,
                            const string &style,
                            double signature,
                            double risk_tolerance,
                            const string &reason,
                            double projection,
                            double continuity,
                            double soul_essence,
                            double soul_alignment)
{
   CoreEvent ev;
   ev.type   = EV_RISK_SCORE;
   ev.source = "RISK_ENGINE";
   ev.v1     = risk_total;
   ev.v2     = risk_regime;
   ev.v3     = risk_fusion;
   Core_EmitEvent(ev);

   CoreEvent ev2;
   ev2.type   = EV_SAFETY_STATE;
   ev2.source = "SAFETY";
   ev2.v1     = safety_state;
   Core_EmitEvent(ev2);

   CoreEvent ev3;
   ev3.type   = EV_MODE_CHANGE;
   ev3.source = "AUTONOMY";
   ev3.v1     = mode;
   Core_EmitEvent(ev3);

   CoreEvent ev4;
   ev4.type   = EV_COLLECTIVE_OPINION;
   ev4.source = "SUPERMIND";
   ev4.v1     = consensus_score;
   ev4.v2     = consensus_conf;
   Core_EmitEvent(ev4);

   CoreEvent ev5;
   ev5.type   = EV_IDENTITY_STATE;
   ev5.source = "IDENTITY";
   ev5.s1     = style;
   ev5.v1     = signature;
   ev5.v2     = risk_tolerance;
   Core_EmitEvent(ev5);

   CoreEvent ev6;
   ev6.type   = EV_SOUL_STATE;
   ev6.source = "SOUL";
   ev6.v1     = soul_essence;
   ev6.v2     = continuity;
   ev6.v3     = soul_alignment;
   Core_EmitEvent(ev6);

   CoreEvent ev7;
   ev7.type   = EV_CONSCIOUS_REFLECTION;
   ev7.source = "CONSCIOUSNESS";
   ev7.s1     = reason;
   ev7.v1     = projection;
   Core_EmitEvent(ev7);
}

// ------------------------------------------------------------
// ؟) Core Event Bus
// ------------------------------------------------------------
struct BusMessage
{
   ENUM_EVENT_TYPE type;
   string          source;
   double          v1, v2, v3;
   string          s1, s2;
   datetime        ts;
   int             priority;
   int             module;
};

BusMessage bus_high[256];
BusMessage bus_norm[1024];

int bus_high_count = 0;
int bus_norm_count = 0;

void Bus_Log(const BusMessage &msg);
void Bus_TrimQueue();

void Bus_Publish(const BusMessage &msg)
{
   if(msg.priority > 5)
      bus_high[bus_high_count++] = msg;
   else
      bus_norm[bus_norm_count++] = msg;

   Bus_TrimQueue();
   Bus_Log(msg);
}

void Bus_TrimQueue()
{
   if(bus_norm_count > 900)
   {
      for(int i=100; i<bus_norm_count; i++)
         bus_norm[i-100] = bus_norm[i];

      bus_norm_count -= 100;
   }
}

struct BusSubscription
{
   ENUM_EVENT_TYPE types[16];
   int count;
};

BusSubscription subs[32]; // برای ۳۲ ماژول

void Bus_Subscribe(int module_id, ENUM_EVENT_TYPE t)
{
   subs[module_id].types[subs[module_id].count++] = t;
}

void Bus_Dispatch()
{
   for(int i=0; i<bus_high_count; i++)
      Bus_Deliver(bus_high[i]);

   bus_high_count = 0;

   for(int i=0; i<bus_norm_count; i++)
      Bus_Deliver(bus_norm[i]);

   bus_norm_count = 0;
}

bool Bus_ModuleInterested(int module, ENUM_EVENT_TYPE type)
{
   if(module < 0 || module >= 32)
      return false;

   return true;
}

void Bus_Deliver(const BusMessage &msg)
{
   for(int module=0; module<32; module++)
   {
      if(Bus_ModuleInterested(module, msg.type))
         Bus_ModuleCallbackSafe(module, msg);
   }
}

void (*Bus_ModuleCallback[32])(const BusMessage &msg);

void Bus_Log(const BusMessage &msg)
{
   int h = FileOpen("Brain_Core\\Bus_Log.txt",
                    FILE_WRITE|FILE_TXT|FILE_COMMON|FILE_READ);

   if(h != INVALID_HANDLE)
   {
      FileSeek(h, 0, SEEK_END);

      FileWrite(h,
         TimeToString(msg.ts),
         msg.source,
         EnumToString(msg.type),
         msg.v1, msg.v2, msg.v3,
         msg.s1, msg.s2);

      FileClose(h);
   }
}

void Bus_Replay()
{
   int h = FileOpen("Brain_Core\\Bus_Log.txt",
                    FILE_READ|FILE_TXT|FILE_COMMON);

   while(!FileIsEnding(h))
   {
      BusMessage msg;
      // load fields...
      Bus_Deliver(msg);
   }

   FileClose(h);
}

void Bus_ModuleCallbackSafe(int module, const BusMessage &msg)
{
   if(module < 0 || module >= 32)
      return;

   if(Bus_ModuleCallback[module] != NULL)
      Bus_ModuleCallback[module](msg);
   else
      Print("⚠️ [BUS] Module callback missing: ", module);
}

// ------------------------------------------------------------
// ؟) bus‑integration
// ------------------------------------------------------------
enum ENUM_MODULE_ID
{
   MOD_RISK,
   MOD_SAFETY,
   MOD_AUTONOMY,
   MOD_SUPERMIND,
   MOD_IDENTITY,
   MOD_SOUL,
   MOD_CONSCIOUSNESS,
   MOD_META_FUSION,
   MOD_EXECUTION
};


void OnRiskEvent(const BusMessage &msg)
{
   if(msg.type == EV_DECISION_MADE)
      Risk_UpdateFromDecision(msg.v1, msg.v2);

   if(msg.type == EV_EXECUTION_RESULT)
      Risk_UpdateFromExecution(msg.v1, msg.v2);

   if(msg.type == EV_ANOMALY_DETECTED)
      Risk_Amplify();
}

void OnSafetyEvent(const BusMessage &msg)
{
   if(msg.type == EV_RISK_SCORE)
      Safety_Update(msg.v1, msg.v2, msg.v3);

   if(msg.type == EV_DRAWDOWN)
      Safety_DD(msg.v1);

   if(msg.type == EV_VOLATILITY_SPIKE)
      Safety_Vol(msg.v1);
}

void OnAutonomyEvent(const BusMessage &msg)
{
if(msg.type == EV_MODE_SUGGESTION)
   {
      int suggested = (int)msg.v1;

      // اگر Safety OK نیست، اولویت با Safety است
      if(current_safety_state >= EMERGENCY)
         return;

      // اگر Soul alignment خیلی پایین نیست، می‌توانیم پیشنهاد Bus را بپذیریم
      if(soul.alignment > 0.4)
         Autonomy_SetMode(suggested);
   }

   if(msg.type == EV_SAFETY_STATE)
      Autonomy_OnSafety(msg.v1);

   if(msg.type == EV_RISK_SCORE)
      Autonomy_OnRisk(msg.v1);

   if(msg.type == EV_ANOMALY_DETECTED)
      Autonomy_OnAnomaly();

   if(msg.type == EV_SOUL_STATE)
      Autonomy_OnSoul(msg.v1, msg.v2);
}

void OnSupermindEvent(const BusMessage &msg)
{
   if(msg.type == EV_MARKET_STATE)
      Supermind_OnMarket(msg.v1, msg.v2);

   if(msg.type == EV_PERFORMANCE_SUMMARY)
      Supermind_OnFeedback(msg.v1);
}

void OnIdentityEvent(const BusMessage &msg)
{
   if(msg.type == EV_PERFORMANCE_SUMMARY)
      Identity_Update(msg.v1, msg.v2);

   if(msg.type == EV_EVOLUTION_STEP)
      Identity_Evolve(msg.v1);
}

void OnSoulEvent(const BusMessage &msg)
{
   if(msg.type == EV_SOUL_NETWORK_STATE)
   {
      double avg_prio   = msg.v1;
      double conflicts  = msg.v2;
      double overload   = msg.v3;

      // اگر تعارض و overload زیاد باشد → کاهش essence
      soul.essence -= 0.01 * conflicts;
      if(overload > 0.5)
         soul.alignment -= 0.02;
   }
   
   if(msg.type == EV_IDENTITY_STATE)
      Soul_OnIdentity(msg.v1, msg.v2);

   if(msg.type == EV_LONG_TERM_PERF)
      Soul_OnLongTerm(msg.v1);

   if(msg.type == EV_CONSCIOUS_REFLECTION)
      Soul_OnReflection(msg.s1, msg.v1);
}

void OnConsciousEvent(const BusMessage &msg)
{
   if(msg.type == EV_CONSCIOUS_NETWORK_CONTEXT)
   {
      bool supermind_dom  = (msg.v1 > 0.5);
      bool cons_spike     = (msg.v2 > 0.5);
      bool safety_loop    = (msg.v3 > 0.5);

      conscious_ctx.supermind_dom  = supermind_dom;
      conscious_ctx.cons_spike     = cons_spike;
      conscious_ctx.safety_loop    = safety_loop;
   }

   if(msg.type == EV_DECISION_MADE)
   {
      // هنگام ساختن reason:
      string reason = "";

      if(conscious_ctx.supermind_dom)
         reason += "Supermind dominant. ";

      if(conscious_ctx.safety_loop)
         reason += "Safety conflict loop active. ";
         
   if(msg.type == EV_DECISION_MADE)
      Conscious_OnDecision(msg.s1, msg.v1);

   if(msg.type == EV_RISK_SCORE)
      Conscious_OnRisk(msg.v1);

   if(msg.type == EV_SOUL_STATE)
      Conscious_OnSoul(msg.v1, msg.v2);
}

void OnFusionEvent(const BusMessage &msg)
{
   if(msg.type == EV_COLLECTIVE_OPINION)
      Fusion_OnCollective(msg.v1, msg.v2);

   if(msg.type == EV_MODE_CHANGE)
      Fusion_OnMode(msg.v1);
}

void OnExecutionEvent(const BusMessage &msg)
{
   if(msg.type == EV_MODE_CHANGE)
      Execution_OnMode(msg.v1);

   if(msg.type == EV_SAFETY_STATE)
      Execution_OnSafety(msg.v1);
}

void InitBus()
{
   Bus_Subscribe(MOD_RISK, EV_DECISION_MADE);
   Bus_Subscribe(MOD_RISK, EV_EXECUTION_RESULT);
   Bus_Subscribe(MOD_RISK, EV_ANOMALY_DETECTED);

   Bus_Subscribe(MOD_SAFETY, EV_RISK_SCORE);
   Bus_Subscribe(MOD_SAFETY, EV_DRAWDOWN);
   Bus_Subscribe(MOD_SAFETY, EV_VOLATILITY_SPIKE);

   Bus_Subscribe(MOD_AUTONOMY, EV_SAFETY_STATE);
   Bus_Subscribe(MOD_AUTONOMY, EV_RISK_SCORE);
   Bus_Subscribe(MOD_AUTONOMY, EV_ANOMALY_DETECTED);
   Bus_Subscribe(MOD_AUTONOMY, EV_SOUL_STATE);

   Bus_Subscribe(MOD_SUPERMIND, EV_MARKET_STATE);
   Bus_Subscribe(MOD_SUPERMIND, EV_PERFORMANCE_SUMMARY);

   Bus_Subscribe(MOD_IDENTITY, EV_PERFORMANCE_SUMMARY);
   Bus_Subscribe(MOD_IDENTITY, EV_EVOLUTION_STEP);

   Bus_Subscribe(MOD_SOUL, EV_IDENTITY_STATE);
   Bus_Subscribe(MOD_SOUL, EV_LONG_TERM_PERF);
   Bus_Subscribe(MOD_SOUL, EV_CONSCIOUS_REFLECTION);

   Bus_Subscribe(MOD_CONSCIOUSNESS, EV_DECISION_MADE);
   Bus_Subscribe(MOD_CONSCIOUSNESS, EV_RISK_SCORE);
   Bus_Subscribe(MOD_CONSCIOUSNESS, EV_SOUL_STATE);

   Bus_Subscribe(MOD_META_FUSION, EV_COLLECTIVE_OPINION);
   Bus_Subscribe(MOD_META_FUSION, EV_MODE_CHANGE);

   Bus_Subscribe(MOD_EXECUTION, EV_MODE_CHANGE);
   Bus_Subscribe(MOD_EXECUTION, EV_SAFETY_STATE);

   Bus_ModuleCallback[MOD_RISK]         = OnRiskEvent;
   Bus_ModuleCallback[MOD_SAFETY]       = OnSafetyEvent;
   Bus_ModuleCallback[MOD_AUTONOMY]     = OnAutonomyEvent;
   Bus_ModuleCallback[MOD_SUPERMIND]    = OnSupermindEvent;
   Bus_ModuleCallback[MOD_IDENTITY]     = OnIdentityEvent;
   Bus_ModuleCallback[MOD_SOUL]         = OnSoulEvent;
   Bus_ModuleCallback[MOD_CONSCIOUSNESS]= OnConsciousEvent;
   Bus_ModuleCallback[MOD_META_FUSION]  = OnFusionEvent;
   Bus_ModuleCallback[MOD_EXECUTION]    = OnExecutionEvent;
}

//====================  bus‑integration  ==================//

int Bus_CalcPriority(const BusMessage &msg)
{
   int p = msg.priority;

   // Safety همیشه بالاترین
   if(msg.type == EV_SAFETY_STATE) p += 5;

   // Risk مهم اما نه بحرانی
   if(msg.type == EV_RISK_SCORE) p += 3;

   // Consciousness و Soul کندتر
   if(msg.type == EV_CONSCIOUS_REFLECTION) p -= 2;

   // Supermind/Swarm adaptive
   if(msg.type == EV_COLLECTIVE_OPINION)
      p += (int)(msg.v2 * 2.0); // confidence

   return p;
}

void Bus_Throttle()
{
   if(bus_norm_count > 800)
   {
      // کاهش نرخ ورود پیام‌های کم‌اهمیت
      throttle_identity      = 0.5;
      throttle_consciousness = 0.5;
      throttle_supermind     = 0.7;
   }
   else
   {
      throttle_identity      = 1.0;
      throttle_consciousness = 1.0;
      throttle_supermind     = 1.0;
   }
}

void Bus_DispatchBatch()
{
   // High priority batch
   for(int i=0; i<bus_high_count; i+=4)
      Bus_DeliverBatch(bus_high, i, 4);

   // Normal batch
   for(int i=0; i<bus_norm_count; i+=8)
      Bus_DeliverBatch(bus_norm, i, 8);
}

void Bus_DeliverBatch(BusMessage &arr[], int start, int count)
{
   for(int i=0; i<count; i++)
      Bus_Deliver(arr[start + i]);
}

BusMessage bus_pool[2048];
int bus_pool_next = 0;

BusMessage* Bus_Alloc()
{
   if(bus_pool_next >= 2048)
      bus_pool_next = 0;

   return &bus_pool[bus_pool_next++];
}

void Bus_Enqueue(const BusMessage &msg)
{
   Bus_Publish(msg);
}

void Bus_DeliverPointer(const BusMessage &msg)
{
   Bus_Deliver(msg);
}

double Bus_Activation(const BusMessage &msg)
{
   double w_module = 1.0;
   double w_type   = 1.0;

   return w_module * w_type * msg.priority;
}

void Bus_SelfOptimize()
{
   if(bus_norm_count > 800)
      Bus_TrimQueue();
}

//===================== Bus Governance Layer =================//
bool Bus_PolicyCheck(const BusMessage &msg)
{
   if(msg.type == EV_SAFETY_STATE)
      return true;

   if(msg.type == EV_RISK_SCORE && msg.v1 >= 0 && msg.v1 <= 1)
      return true;

   if(msg.type == EV_COLLECTIVE_OPINION && msg.v2 < 0.2)
      return false; // confidence پایین → رد

   if(msg.type == EV_CONSCIOUS_REFLECTION && bus_norm_count > 800)
      return false; // overload → رد

   return true;
}

bool Bus_PermissionCheck(int module, ENUM_EVENT_TYPE type)
{
   if(module == MOD_EXECUTION && type == EV_SAFETY_STATE)
      return false;

   if(module == MOD_SOUL && type == EV_MODE_CHANGE)
      return false;

   if(module == MOD_SUPERMIND && type == EV_RISK_SCORE)
      return false;

   if(module == MOD_AUTONOMY && type == EV_IDENTITY_STATE)
      return false;

   return true;
}

datetime last_sent[32];
int      sent_count[32];

bool Bus_RateLimit(int module)
{
   datetime now = TimeCurrent();

   if(now - last_sent[module] >= 1)
   {
      sent_count[module] = 0;
      last_sent[module]  = now;
   }

   int limit = 10; // default

   if(module == MOD_SUPERMIND) limit = 5;
   if(module == MOD_CONSCIOUSNESS) limit = 1;
   if(module == MOD_SOUL) limit = 1;
   if(module == MOD_IDENTITY) limit = 1;
   if(module == MOD_SWARM) limit = 10;

   if(sent_count[module] >= limit)
      return false;

   sent_count[module]++;
   return true;
}

bool module_sandboxed[32];

void Bus_Sandbox(int module)
{
   module_sandboxed[module] = true;
   Print("🛑 [BUS] Module sandboxed: ", module);
}

void Bus_GovernanceGate(int module, const BusMessage &msg)
{
   if(module_sandboxed[module])
      return;
}

int Bus_PriorityOf(ENUM_EVENT_TYPE t)
{
   if(t == EV_SAFETY_STATE) return 100;
   if(t == EV_RISK_SCORE) return 90;
   if(t == EV_SOUL_STATE) return 80;
   if(t == EV_MODE_CHANGE) return 70;
   if(t == EV_COLLECTIVE_OPINION) return 50;
   if(t == EV_IDENTITY_STATE) return 40;
   if(t == EV_CONSCIOUS_REFLECTION) return 30;

   return 10;
}


bool Bus_GovernanceCheck(int module, const BusMessage &msg)
{
   if(!Bus_PermissionCheck(module, msg.type))
      return false;

   if(!Bus_PolicyCheck(msg))
      return false;

   if(!Bus_RateLimit(module))
      return false;

   if(module_sandboxed[module])
      return false;

   return true;
}

void Bus_ApplyGovernance(int module, const BusMessage &msg)
{
   if(!Bus_GovernanceCheck(module, msg))
   {
      Bus_Sandbox(module);
      return;
   }
}

//========================  Bus Intelligence Layer  ===============//

struct BusTelemetryData
{
   int count_by_type[64];
   int count_by_module[32];
   int count_by_type_total;
   int conflicts;
   int sandbox_events;
   int overload_events;
   double avg_priority;
   double avg_latency;
};

void BusTelemetry_OnMessage(const BusMessage &msg)
{
   tele.count_by_type[msg.type]++;
   tele.count_by_module[msg.module]++;
   tele.count_by_type_total++;
   tele.avg_priority = 0.9*tele.avg_priority + 0.1*msg.priority;
}

struct BusPattern
{
   bool supermind_overdominant;
   bool safety_conflict_loop;
   bool consciousness_spike;
   bool identity_silence;
};

void BusPatternMiner_Run()
{
   patterns.supermind_overdominant =
      tele.count_by_module[MOD_SUPERMIND] >
      0.5 * tele.count_by_type_total;

   patterns.safety_conflict_loop =
      tele.conflicts > 10 && tele.count_by_type[EV_SAFETY_STATE] > 5;

   patterns.consciousness_spike =
      tele.count_by_module[MOD_CONSCIOUSNESS] > 3;

   patterns.identity_silence =
      tele.count_by_module[MOD_IDENTITY] == 0;
}

struct BusAnomaly
{
   bool overload;
   bool module_spike;
   bool missing_signal;
   bool conflict_storm;
};

void BusAnomalyDetector_Run()
{
   anomaly.overload = tele.overload_events > 3;

   anomaly.module_spike =
      Max(tele.count_by_module) >
      3 * Avg(tele.count_by_module);

   anomaly.missing_signal =
      tele.count_by_type[EV_RISK_SCORE] == 0 ||
      tele.count_by_type[EV_SAFETY_STATE] == 0;

   anomaly.conflict_storm =
      tele.conflicts > 20;
}

BusMessage bus_anomaly_msg;
bus_anomaly_msg.type = EV_BUS_ANOMALY;
bus_anomaly_msg.source = "BUS_INTELLIGENCE";
bus_anomaly_msg.v1 = anomaly.overload;
bus_anomaly_msg.v2 = anomaly.module_spike;
bus_anomaly_msg.v3 = anomaly.conflict_storm;
Bus_Publish(bus_anomaly_msg);

void BusAdaptiveController_Run()
{
   if(anomaly.overload)
      throttle_consciousness = 0.5;

   if(patterns.supermind_overdominant)
      event_importance[EV_COLLECTIVE_OPINION] -= 0.2;

   if(patterns.identity_silence)
      event_importance[EV_IDENTITY_STATE] += 0.3;

   if(anomaly.conflict_storm)
      batch_size += 2;
}

void BusIntelligenceCycle()
{
   BusPatternMiner_Run();
   BusAnomalyDetector_Run();
   BusAdaptiveController_Run();

   // ارسال گزارش به Soul
BusMessage bus_soul_msg;
bus_soul_msg.type = EV_SOUL_NETWORK_STATE;
bus_soul_msg.source = "BUS_INTELLIGENCE";
bus_soul_msg.v1 = tele.avg_priority;
bus_soul_msg.v2 = tele.conflicts;
bus_soul_msg.v3 = anomaly.overload;
Bus_Publish(bus_soul_msg);

   // ارسال گزارش به Consciousness
BusMessage bus_conscious_msg;
bus_conscious_msg.type = EV_CONSCIOUS_NETWORK_CONTEXT;
bus_conscious_msg.source = "BUS_INTELLIGENCE";
bus_conscious_msg.v1 = patterns.supermind_overdominant;
bus_conscious_msg.v2 = patterns.consciousness_spike;
bus_conscious_msg.v3 = patterns.safety_conflict_loop;
Bus_Publish(bus_conscious_msg);

   // ارسال پیشنهاد به Autonomy
   if(anomaly.overload || patterns.safety_conflict_loop)
   {
      BusMessage bus_mode_msg;
      bus_mode_msg.type = EV_MODE_SUGGESTION;
      bus_mode_msg.source = "BUS_INTELLIGENCE";
      bus_mode_msg.v1 = AUT_OBSERVE;
      Bus_Publish(bus_mode_msg);
   }
}
