//+------------------------------------------------------------------+
//|                                            Brain_Executor_EA.mq5 |
//|                                      Copyright 2026, Your Name   |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026"
#property link      "https://www.mql5.com"
#property version   "2.00"

// ورود فایل هسته مغزی به اکسپرت جهت اتصال مستقیم ساختارها و متدها
#include "Brain.mqh"
#include <Trade\Trade.mqh>

//--- تنظیمات ورودی اکسپرت
input group "=== تنظیمات ارتباطی و امنیتی ==="
input ulong    InpMagicNumber = 20260603;                     // مجیک نامبر اختصاصی اکسپرت

input group "=== مدیریت ریسک و سود (پیشرفته) ==="
input double   InpLotSize            = 0.1;   // حجم ثابت معاملات

input bool     InpUseBreakEven       = true;  // فعالسازی بریک ایون
input double   InpBreakEvenStep      = 20.0;  // میزان سود به پیپ برای فعالسازی بریک ایون
input double   InpBreakEvenLock      = 2.0;   // مقدار قفل سود به پیپ در بریک ایون

input bool     InpUseRiskFree        = true;  // فعالسازی ریسک فری
input double   InpRiskFreeStep       = 35.0;  // میزان سود به پیپ برای فعالسازی ریسک فری
input double   InpRiskFreeLock       = 10.0;  // مقدار قفل سود به پیپ در ریسک فری

input bool     InpUsePartialTP       = true;  // فعالسازی سیو سود (Partial Close)
input double   InpPartialPct         = 50.0;  // درصد خروج از حجم در هدف اول
input double   InpPartialStep        = 30.0;  // میزان سود به پیپ برای اجرای سیو سود اولیه
input bool     InpTrailingTP         = true;  // فعالسازی تریلینگ تیک‌پروفیت
input double   InpTrailingStep       = 15.0;  // گام جابجایی تیک‌پروفیت به پیپ
//--------------------------------------
input group "=== Hybrid Management ==="
input bool     InpUseRBasedManagement = true;  // فعالسازی Hybrid: Forex=pip, Crypto/Metals=R

input group "=== R-Based Settings For Crypto & Metals ==="
input double   InpTP1TriggerR         = 1.0;   // فعالسازی TP1 در 1R
input double   InpBreakEvenTriggerR   = 1.0;   // فعالسازی BE در 1R
input double   InpBreakEvenLockR      = 0.05;  // قفل سود BE به صورت درصدی از R
input double   InpRiskFreeTriggerR    = 1.5;   // فعالسازی RF در 1.5R
input double   InpRiskFreeLockR       = 0.20;  // قفل سود RF به صورت درصدی از R

//--- متغیرهای عمومی سیستم
CBrain* brain_core;     // اشاره‌گر به کلاس مرجع سیستم
CTrade              trade_engine;   // موتور اجرای معاملات متاتریدر
string              symbols[];      // آرایه داینامیک واچ لیست (پر شدن خودکار)
ulong previous_positions[];
ulong tracked_setup_ids[];
ulong tracked_position_tickets[];
bool  tracked_tp1_done[];

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
  {
   // ۱. تنظیمات موتور معامله‌گر
   trade_engine.SetExpertMagicNumber(InpMagicNumber);
   trade_engine.SetDeviationInPoints(10);
   trade_engine.SetTypeFilling(ORDER_FILLING_FOK);
   
   // ۲. شناسایی هوشمند و خودکار تمام نمادهای موجود در Market Watch
   int total_market_watch_symbols = SymbolsTotal(true); 
   
   if(total_market_watch_symbols <= 0)
     {
      Print("خطا: هیچ نمادی در پنجره Market Watch فعال نیست!");
      return(INIT_FAILED);
     }
   
   // تغییر سایز آرایه نمادها بر اساس تعداد واقعی واچ‌لیست لایو ترمینال
   ArrayResize(symbols, total_market_watch_symbols);
   
   // پر کردن آرایه با نام دقیق نمادها (همراه با هر نوع پیشوند یا پسوند بروکر)
   for(int i = 0; i < total_market_watch_symbols; i++)
     {
      symbols[i] = SymbolName(i, true);
      Print("نماد شناسایی شده در واچ لیست: ", symbols[i]);
     }

   Print("مجموعاً ", total_market_watch_symbols, " نماد به صورت خودکار و داینامیک شناسایی شدند.");

   // ۳. ایجاد نمونه پویا از هسته مغزی و تزریق استراتژی ماتریسی به آن
   brain_core = new CBrain();
   CAIReadyStrategy* strategy_ptr = new CAIReadyStrategy();
   
   if(!brain_core.InitializeBrain(symbols, strategy_ptr))
     {
      Print("خطا در راه‌اندازی و کانکشن اولیه CBrain.");
      return(INIT_FAILED);
     }

   Print("اکسبیرت اجرایی Brain با موفقیت لود شد. پایش هوشمند واچ‌لیست فعال است.");
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   // حذف امن اشاره‌گرها از حافظه پویای سیستم برای جلوگیری از نشت حافظه
   if(CheckPointer(brain_core) == POINTER_DYNAMIC)
      delete brain_core;
  }
void CaptureCurrentPositions(ulong &arr[])
  {
   int total = PositionsTotal();
   ArrayResize(arr, total);
   int idx = 0;
   for(int i = 0; i < total; i++)
     {
      if(PositionGetSymbol(i) == "")
         continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)  // ← اضافه
         continue;
      arr[idx++] = PositionGetInteger(POSITION_TICKET);
     }
   ArrayResize(arr, idx);
  }

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
  {
   static datetime last_heartbeat = 0;
   datetime current_time = TimeCurrent();

   brain_core.ProcessNextTick();

   if(current_time - last_heartbeat >= 60)
     {
      int total_symbols = ArraySize(symbols);
      Print("=== [گزارش سلامت پورت اتصال فایل] زمان: ", TimeToString(current_time, TIME_DATE|TIME_SECONDS), " ===");
      Print("-> فایل کانکت است. در حال پایش موازی و هم‌زمان ", total_symbols, " نماد از واچ‌لیست.");

      if(total_symbols > 0)
        {
         MqlRates test_rates[];
         if(CopyRates(symbols[0], PERIOD_M1, 0, 1, test_rates) > 0)
            Print("-> جریان دیتای چارت مستقل برقرار است. پورت خط لوله [", symbols[0], "] کاملاً زنده است.");
         else
            Print("-> هشدار: پورت دیتای فید قطع است! وضعیت اتصال به شبکه را بررسی کنید.");
        }

      Print("==================================================================");
      last_heartbeat = current_time;
     }

   TradeSetup pending_setups[];
   int active_setups_count = brain_core.FetchPendingSetups(pending_setups);

   if(active_setups_count > 0)
      Print("💥 سیگنال لایو از فایل دریافت شد. تعداد ستاپ‌های جاری در استخر: ", active_setups_count);

   for(int i = 0; i < active_setups_count; i++)
     {
      if(pending_setups[i].state == STATE_PENDING)
        {
          if(IsSetupAlreadyExecuted(pending_setups[i].setup_id))
           {
            TradeExecutionReport recovery_report;
            InitExecutionReport(recovery_report,
                                pending_setups[i].setup_id,
                                EXEC_EVENT_ORDER_OPENED,
                                STATE_ACTIVE,
                                REPORT_SOURCE_RECOVERY);

            string symbol = "";
            ulong position_ticket = 0;
            double volume = 0.0;

            if(FindPositionBySetupId(pending_setups[i].setup_id, symbol, position_ticket, volume))
              {
               recovery_report.position_ticket = position_ticket;
               recovery_report.filled_volume = volume;
               recovery_report.requested_volume = volume;
               recovery_report.management_action = MANAGE_RECOVERY_SYNC;

               double open_price = 0.0, sl = 0.0, tp = 0.0;
               datetime open_time = 0;
               string live_symbol = "";

               if(LoadLivePositionByTicket(position_ticket,
                                           live_symbol,
                                           recovery_report.filled_volume,
                                           open_price,
                                           sl,
                                           tp,
                                           open_time))
                 {
                  recovery_report.entry_price = open_price;
                  recovery_report.opened_price = open_price;
                  recovery_report.sl = sl;
                  recovery_report.tp = tp;
                  recovery_report.opened_time = open_time;
                 }

               AddTrackedPosition(pending_setups[i].setup_id, position_ticket);
               recovery_report.note = "executor recovery sync: setup already active";
               PushExecutionReport(recovery_report);
               continue;
              }

            // اگر setup اجراشده فرض شد ولی پوزیشن زنده recover نشد،
            // آن را active اعلام نکن؛ اجازه بده مسیر open عادی اجرا شود.
           }


         Print("🚀 فرمان ورود از فایل صادر شد. ارسال اردر مارکت هوشمند برای نماد: ", pending_setups[i].symbol);
         ExecuteMarketOrder(pending_setups[i]);
        }
      else if(pending_setups[i].state == STATE_EARLY_EXIT)
        {
         Print("⚠️ فرمان خروج اضطراری از فایل صادر شد. بستن پوزیشن ستاپ: ", pending_setups[i].setup_id);
         ExecuteEarlyExit(pending_setups[i].setup_id);
        }
     }

   DetectManualClosedPositions();
   ManageActivePositions();
  }
// -----------------------------------------------------------------------------
// Track helpers
// -----------------------------------------------------------------------------
void AddTrackedPosition(const ulong setup_id, const ulong position_ticket)
  {
   if(setup_id == 0 || position_ticket == 0)
      return;

   for(int i = 0; i < ArraySize(tracked_setup_ids); i++)
     {
      if(tracked_setup_ids[i] == setup_id)
        {
         tracked_position_tickets[i] = position_ticket;
         return;
        }
      if(tracked_position_tickets[i] == position_ticket)
        {
         tracked_setup_ids[i] = setup_id;
         return;
        }
     }

   int n = ArraySize(tracked_setup_ids);
   ArrayResize(tracked_setup_ids, n + 1);
   ArrayResize(tracked_position_tickets, n + 1);
   ArrayResize(tracked_tp1_done, n + 1);        // ← اضافه
   tracked_setup_ids[n]        = setup_id;
   tracked_position_tickets[n] = position_ticket;
   tracked_tp1_done[n]         = false;         // ← اضافه
  }

void RemoveTrackedPositionByIndex(const int index)
  {
   int n = ArraySize(tracked_setup_ids);
   if(index < 0 || index >= n)
      return;

   for(int i = index; i < n - 1; i++)
     {
      tracked_setup_ids[i]        = tracked_setup_ids[i + 1];
      tracked_position_tickets[i] = tracked_position_tickets[i + 1];
      tracked_tp1_done[i]         = tracked_tp1_done[i + 1];   // ← اضافه
     }

   ArrayResize(tracked_setup_ids, n - 1);
   ArrayResize(tracked_position_tickets, n - 1);
   ArrayResize(tracked_tp1_done, n - 1);                        // ← اضافه
  }
//------------------------------------------------------------------------------
bool GetTrackedTP1Done(const ulong setup_id)
  {
   int idx = FindTrackedIndexBySetupId(setup_id);
   if(idx < 0) return false;
   return tracked_tp1_done[idx];
  }

void SetTrackedTP1Done(const ulong setup_id)
  {
   int idx = FindTrackedIndexBySetupId(setup_id);
   if(idx >= 0)
      tracked_tp1_done[idx] = true;
  }


// -----------------------------------------------------------------------------
// Report helpers
// -----------------------------------------------------------------------------
void InitExecutionReport(TradeExecutionReport &report,
                         const ulong setup_id,
                         const ENUM_EXECUTION_EVENT event_type,
                         const ENUM_SETUP_STATE state,
                         const ENUM_REPORT_SOURCE source = REPORT_SOURCE_EXECUTOR)
  {
   ZeroMemory(report);
   report.setup_id = setup_id;
   report.event_type = event_type;
   report.state = state;
   report.source = source;
   report.event_time = TimeCurrent();
   report.close_reason = CLOSE_REASON_NONE;
   report.management_action = MANAGE_NONE;
  }

void PushExecutionReport(const TradeExecutionReport &report)
  {
   brain_core.SyncSetupReport(report);
  }
//-----------------------------------------------
double PipSize(const string symbol)
  {
   int digits = (int)SymbolInfoInteger(symbol, SYMBOL_DIGITS);
   double point = SymbolInfoDouble(symbol, SYMBOL_POINT);

   if(digits == 3 || digits == 5)
      return point * 10.0;

   return point;
  }

//-----------------------------------------------
bool LoadLivePositionBySymbol(const string symbol,
                              ulong &position_ticket,
                              double &volume,
                              double &open_price,
                              double &sl,
                              double &tp,
                              datetime &open_time)
  {
   if(!PositionSelect(symbol))
      return false;

   position_ticket = (ulong)PositionGetInteger(POSITION_TICKET);
   volume          = PositionGetDouble(POSITION_VOLUME);
   open_price      = PositionGetDouble(POSITION_PRICE_OPEN);
   sl              = PositionGetDouble(POSITION_SL);
   tp              = PositionGetDouble(POSITION_TP);
   open_time       = (datetime)PositionGetInteger(POSITION_TIME);
   return true;
  }

bool LoadLatestDealForPosition(const ulong position_ticket,
                               ulong &deal_ticket,
                               double &deal_price,
                               double &deal_volume,
                               double &deal_profit,
                               double &deal_commission,
                               double &deal_swap,
                               double &deal_fee,
                               datetime &deal_time)
  {
   deal_ticket = 0;
   deal_price = 0.0;
   deal_volume = 0.0;
   deal_profit = 0.0;
   deal_commission = 0.0;
   deal_swap = 0.0;
   deal_fee = 0.0;
   deal_time = 0;

   if(!HistorySelect(0, TimeCurrent()))
      return false;

   int total = HistoryDealsTotal();
   for(int i = total - 1; i >= 0; i--)
     {
      ulong ticket = HistoryDealGetTicket(i);
      if(ticket == 0)
         continue;

      if((ulong)HistoryDealGetInteger(ticket, DEAL_POSITION_ID) != position_ticket)
         continue;

      deal_ticket     = ticket;
      deal_price      = HistoryDealGetDouble(ticket, DEAL_PRICE);
      deal_volume     = HistoryDealGetDouble(ticket, DEAL_VOLUME);
      deal_profit     = HistoryDealGetDouble(ticket, DEAL_PROFIT);
      deal_commission = HistoryDealGetDouble(ticket, DEAL_COMMISSION);
      deal_swap       = HistoryDealGetDouble(ticket, DEAL_SWAP);
      deal_fee        = HistoryDealGetDouble(ticket, DEAL_FEE);
      deal_time       = (datetime)HistoryDealGetInteger(ticket, DEAL_TIME);
      return true;
     }

   return false;
  }

bool FindPositionBySetupId(const ulong setup_id,
                           string &symbol,
                           ulong &position_ticket,
                           double &volume)
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      string pos_symbol = PositionGetSymbol(i);
      if(pos_symbol == "")
         continue;

      if(!PositionSelect(pos_symbol))
         continue;

      string comment = PositionGetString(POSITION_COMMENT);
      long magic = PositionGetInteger(POSITION_MAGIC);

      if(magic != InpMagicNumber)
         continue;

      if(!IsSetupCommentMatch(comment, setup_id))
         continue;

      symbol = pos_symbol;
      position_ticket = (ulong)PositionGetInteger(POSITION_TICKET);
      volume = PositionGetDouble(POSITION_VOLUME);
      return true;
     }

   return false;
  }
//---------------------------------------------------------------------------
bool HasCommentFlag(const string comment, const string flag)
  {
   if(comment == "")
      return false;

   string token = "|" + flag;
   return (StringFind(comment, token) >= 0);
  }

string BuildSetupComment(const ulong setup_id, const bool tp1_done)
  {
   string comment = IntegerToString((long)setup_id);
   if(tp1_done)
      comment += "|TP1";
   return comment;
  }

bool IsTP1Done(const string comment)
  {
   return HasCommentFlag(comment, "TP1");
  }

double NormalizeVolumeBySymbol(const string symbol, double volume)
  {
   double min_volume  = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
   double max_volume  = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
   double step_volume = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);

   if(step_volume <= 0.0)
      return volume;

   volume = MathMax(min_volume, MathMin(max_volume, volume));
   volume = MathFloor(volume / step_volume) * step_volume;

   int digits = 0;
   double temp_step = step_volume;
   while(temp_step < 1.0 && digits < 8)
     {
      temp_step *= 10.0;
      digits++;
     }

   return NormalizeDouble(volume, digits);
  }





//---------------------------------------------------------------------------
bool IsSetupCommentMatch(const string comment, const ulong setup_id)
  {
   string target = IntegerToString((long)setup_id);
   if(comment == target)
      return true;

   string prefix = target + "|";
   if(StringLen(comment) > StringLen(prefix) && StringSubstr(comment, 0, StringLen(prefix)) == prefix)
      return true;

   return false;
  }

bool LoadLivePositionByTicket(const ulong target_ticket,
                              string &symbol,
                              double &volume,
                              double &open_price,
                              double &sl,
                              double &tp,
                              datetime &open_time)
  {
   if(target_ticket == 0)
      return false;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      string pos_symbol = PositionGetSymbol(i);
      if(pos_symbol == "")
         continue;

      if(!PositionSelectByTicket(target_ticket))  // ← تغییر: ticket-based
         continue;

      ulong ticket = (ulong)PositionGetInteger(POSITION_TICKET);
      if(ticket != target_ticket)
         continue;

      symbol     = pos_symbol;
      volume     = PositionGetDouble(POSITION_VOLUME);
      open_price = PositionGetDouble(POSITION_PRICE_OPEN);
      sl         = PositionGetDouble(POSITION_SL);
      tp         = PositionGetDouble(POSITION_TP);
      open_time  = (datetime)PositionGetInteger(POSITION_TIME);
      return true;
     }

   return false;
  }


int FindTrackedIndexBySetupId(const ulong setup_id)
  {
   for(int i = 0; i < ArraySize(tracked_setup_ids); i++)
     {
      if(tracked_setup_ids[i] == setup_id)
         return i;
     }
   return -1;
  }

int FindTrackedIndexByTicket(const ulong position_ticket)
  {
   for(int i = 0; i < ArraySize(tracked_position_tickets); i++)
     {
      if(tracked_position_tickets[i] == position_ticket)
         return i;
     }
   return -1;
  }

bool FindTrackedPositionBySetupId(const ulong setup_id, ulong &position_ticket)
  {
   int idx = FindTrackedIndexBySetupId(setup_id);
   if(idx < 0)
      return false;

   position_ticket = tracked_position_tickets[idx];
   return (position_ticket != 0);
  }

void RemoveTrackedPositionBySetupId(const ulong setup_id)
  {
   int idx = FindTrackedIndexBySetupId(setup_id);
   if(idx >= 0)
      RemoveTrackedPositionByIndex(idx);
  }

void RemoveTrackedPositionByTicket(const ulong position_ticket)
  {
   int idx = FindTrackedIndexByTicket(position_ticket);
   if(idx >= 0)
      RemoveTrackedPositionByIndex(idx);
  }


//---------------------------------------------------------------------------
void ExecuteMarketOrder(const TradeSetup &setup)
  {
   TradeExecutionReport report;
   InitExecutionReport(report,
                       setup.setup_id,
                       EXEC_EVENT_SENT_TO_EXECUTOR,
                       STATE_PENDING);

   report.entry_price = setup.entry_price;
   report.sl = setup.sl;
   report.tp = setup.tp;
   report.requested_volume = InpLotSize;
   report.note = "setup received by executor";
   PushExecutionReport(report);

   double ask = SymbolInfoDouble(setup.symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(setup.symbol, SYMBOL_BID);

   if(ask <= 0.0 || bid <= 0.0)
     {
      InitExecutionReport(report,
                          setup.setup_id,
                          EXEC_EVENT_FAILED,
                          STATE_FAILED);
      report.entry_price = setup.entry_price;
      report.sl = setup.sl;
      report.tp = setup.tp;
      report.requested_volume = InpLotSize;
      report.executor_retcode = -1;
      report.executor_retmsg = "invalid market prices";
      report.note = "executor could not read bid/ask";
      PushExecutionReport(report);
      return;
     }

   bool sent = false;
   int isl_digits = (int)SymbolInfoInteger(setup.symbol, SYMBOL_DIGITS);
string setup_comment = IntegerToString((long)setup.setup_id) + 
                       "|ISL=" + DoubleToString(setup.sl, isl_digits);


   if(setup.trade_type == ORDER_TYPE_BUY)
      sent = trade_engine.Buy(InpLotSize, setup.symbol, ask, setup.sl, setup.tp, setup_comment);
   else if(setup.trade_type == ORDER_TYPE_SELL)
      sent = trade_engine.Sell(InpLotSize, setup.symbol, bid, setup.sl, setup.tp, setup_comment);
   else
     {
      InitExecutionReport(report,
                          setup.setup_id,
                          EXEC_EVENT_FAILED,
                          STATE_FAILED);
      report.executor_retcode = -2;
      report.executor_retmsg = "unsupported trade_type";
      report.note = "executor rejected unsupported order type";
      PushExecutionReport(report);
      return;
     }

   if(!sent)
     {
      InitExecutionReport(report,
                          setup.setup_id,
                          EXEC_EVENT_FAILED,
                          STATE_FAILED);
      report.entry_price = setup.entry_price;
      report.sl = setup.sl;
      report.tp = setup.tp;
      report.requested_volume = InpLotSize;
      report.executor_retcode = (int)trade_engine.ResultRetcode();
      report.executor_retmsg = trade_engine.ResultRetcodeDescription();
      report.order_ticket = trade_engine.ResultOrder();
      report.deal_ticket = trade_engine.ResultDeal();
      report.note = "market order send failed";
      PushExecutionReport(report);
      return;
     }

   InitExecutionReport(report,
                       setup.setup_id,
                       EXEC_EVENT_ORDER_OPENED,
                       STATE_ACTIVE);

   report.order_ticket = trade_engine.ResultOrder();
   report.deal_ticket = trade_engine.ResultDeal();
   report.executor_retcode = (int)trade_engine.ResultRetcode();
   report.executor_retmsg = trade_engine.ResultRetcodeDescription();
   report.requested_volume = InpLotSize;
   report.filled_volume = InpLotSize;
   report.entry_price = setup.entry_price;
   report.sl = setup.sl;
   report.tp = setup.tp;
   report.note = "market order opened";

   ulong position_ticket = 0;
   double live_volume = 0.0;
   double open_price = 0.0;
   double live_sl = 0.0;
   double live_tp = 0.0;
   datetime open_time = 0;

   string found_symbol = "";
   if(FindPositionBySetupId(setup.setup_id,
                            found_symbol,
                            position_ticket,
                            live_volume))
     {
      string live_symbol = "";
      if(LoadLivePositionByTicket(position_ticket,
                                  live_symbol,
                                  live_volume,
                                  open_price,
                                  live_sl,
                                  live_tp,
                                  open_time))
        {
         report.position_ticket = position_ticket;
         report.filled_volume = live_volume;
         report.opened_price = open_price;
         report.entry_price = open_price;
         report.sl = live_sl;
         report.tp = live_tp;
         report.opened_time = open_time;
        }
      else
        {
         report.position_ticket = position_ticket;
         report.filled_volume = live_volume;
        }

      AddTrackedPosition(setup.setup_id, position_ticket);
     }
   else if(LoadLivePositionBySymbol(setup.symbol,
                                    position_ticket,
                                    live_volume,
                                    open_price,
                                    live_sl,
                                    live_tp,
                                    open_time))
     {
      report.position_ticket = position_ticket;
      report.filled_volume = live_volume;
      report.opened_price = open_price;
      report.entry_price = open_price;
      report.sl = live_sl;
      report.tp = live_tp;
      report.opened_time = open_time;

      AddTrackedPosition(setup.setup_id, position_ticket);
     }
   else
     {
      report.opened_price = (setup.trade_type == ORDER_TYPE_BUY ? ask : bid);
      report.opened_time = TimeCurrent();
     }

   PushExecutionReport(report);
  }

void ExecuteEarlyExit(ulong setup_id)
  {
   TradeExecutionReport report;
   InitExecutionReport(report,
                       setup_id,
                       EXEC_EVENT_CLOSE_REQUESTED,
                       STATE_EARLY_EXIT);

   report.management_action = MANAGE_FORCE_CLOSE;
   report.note = "executor received early-exit request";
   PushExecutionReport(report);

   string symbol = "";
   ulong position_ticket = 0;
   double current_volume = 0.0;

   if(!FindPositionBySetupId(setup_id, symbol, position_ticket, current_volume))
     {
      RemoveTrackedPositionBySetupId(setup_id);

      InitExecutionReport(report,
                          setup_id,
                          EXEC_EVENT_ORDER_CLOSED,
                          STATE_CLOSED);
      report.management_action = MANAGE_FORCE_CLOSE;
      report.is_final_close = true;
      report.position_ticket = position_ticket;
      report.closed_volume = 0.0;
      report.note = "early-exit requested but no live position found; treating as already closed";
      PushExecutionReport(report);
      return;
     }

   if(!PositionSelect(symbol))
     {
      InitExecutionReport(report,
                          setup_id,
                          EXEC_EVENT_FAILED,
                          STATE_FAILED);
      report.management_action = MANAGE_FORCE_CLOSE;
      report.position_ticket = position_ticket;
      report.executor_retcode = -3;
      report.executor_retmsg = "PositionSelect failed during early exit";
      report.note = "could not reload live position";
      PushExecutionReport(report);
      return;
     }

   double volume_before = PositionGetDouble(POSITION_VOLUME);

   if(!trade_engine.PositionClose(symbol))
     {
      InitExecutionReport(report,
                          setup_id,
                          EXEC_EVENT_FAILED,
                          STATE_FAILED);
      report.management_action = MANAGE_FORCE_CLOSE;
      report.position_ticket = position_ticket;
      report.closed_volume = volume_before;
      report.executor_retcode = (int)trade_engine.ResultRetcode();
      report.executor_retmsg = trade_engine.ResultRetcodeDescription();
      report.note = "position close failed";
      PushExecutionReport(report);
      return;
     }

   InitExecutionReport(report,
                       setup_id,
                       EXEC_EVENT_ORDER_CLOSED,
                       STATE_CLOSED);

   report.management_action = MANAGE_FORCE_CLOSE;
   report.position_ticket = position_ticket;
   report.order_ticket = trade_engine.ResultOrder();
   report.deal_ticket = trade_engine.ResultDeal();
   report.closed_volume = volume_before;
   report.is_final_close = true;
   report.executor_retcode = (int)trade_engine.ResultRetcode();
   report.executor_retmsg = trade_engine.ResultRetcodeDescription();
   report.note = "position force-closed by executor";

   double deal_price = 0.0;
   double deal_volume = 0.0;
   double deal_profit = 0.0;
   double deal_commission = 0.0;
   double deal_swap = 0.0;
   double deal_fee = 0.0;
   datetime deal_time = 0;

   if(LoadLatestDealForPosition(position_ticket,
                                report.deal_ticket,
                                deal_price,
                                deal_volume,
                                deal_profit,
                                deal_commission,
                                deal_swap,
                                deal_fee,
                                deal_time))
     {
      report.closed_price = deal_price;
      report.closed_volume = deal_volume;
      report.realized_profit = deal_profit;
      report.commission = deal_commission;
      report.swap = deal_swap;
      report.fees = deal_fee;
      report.closed_time = deal_time;
     }
   else
     {
      report.closed_time = TimeCurrent();
     }

   RemoveTrackedPositionByTicket(position_ticket);
   PushExecutionReport(report);
  }

//-----------------------------------------------------------------------------
void DetectManualClosedPositions()
  {
   ulong current_positions[];
   CaptureCurrentPositions(current_positions);

   for(int i = ArraySize(tracked_setup_ids) - 1; i >= 0; i--)
     {
      ulong setup_id = tracked_setup_ids[i];
      ulong tracked_position = tracked_position_tickets[i];
      bool still_exists = false;

      for(int j = 0; j < ArraySize(current_positions); j++)
        {
         if(current_positions[j] == tracked_position)
           {
            still_exists = true;
            break;
           }
        }

      if(still_exists)
         continue;

      TradeExecutionReport report;
      InitExecutionReport(report,
                          setup_id,
                          EXEC_EVENT_ORDER_CLOSED,
                          STATE_CLOSED);

      report.position_ticket = tracked_position;
      report.is_final_close = true;
      report.note = "tracked live position disappeared; probable manual close";

      double deal_price = 0.0;
      double deal_volume = 0.0;
      double deal_profit = 0.0;
      double deal_commission = 0.0;
      double deal_swap = 0.0;
      double deal_fee = 0.0;
      datetime deal_time = 0;

      if(LoadLatestDealForPosition(tracked_position,
                                   report.deal_ticket,
                                   deal_price,
                                   deal_volume,
                                   deal_profit,
                                   deal_commission,
                                   deal_swap,
                                   deal_fee,
                                   deal_time))
        {
         report.closed_price = deal_price;
         report.closed_volume = deal_volume;
         report.realized_profit = deal_profit;
         report.commission = deal_commission;
         report.swap = deal_swap;
         report.fees = deal_fee;
         report.closed_time = deal_time;
        }
      else
        {
         report.closed_time = TimeCurrent();
        }

      PushExecutionReport(report);
      RemoveTrackedPositionByIndex(i);
     }
  }
//-----------------------------------------------------------------------------
bool ExecutePartialTP(const ulong setup_id,
                      const string symbol,
                      const ulong position_ticket,
                      const double current_volume,
                      const double close_volume,
                      const double current_sl,
                      const double current_tp,
                      const string current_comment)
  {
   if(close_volume <= 0.0 || current_volume <= 0.0)
      return false;

   if(!trade_engine.PositionClosePartial(symbol, close_volume))
      return false;
 // ← اضافه: retcode check برای جلوگیری از گزارش موفقیت اشتباه
   if(trade_engine.ResultRetcode() != TRADE_RETCODE_DONE)
      return false;
   
   TradeExecutionReport report;
   InitExecutionReport(report,
                       setup_id,
                       EXEC_EVENT_MANAGED,
                       STATE_ACTIVE);

   report.position_ticket = position_ticket;
   report.closed_volume = close_volume;
   report.sl = current_sl;
   report.tp = current_tp;
   report.management_action = MANAGE_PARTIAL_CLOSE;
   report.note = "partial TP executed";
   report.order_ticket = trade_engine.ResultOrder();
   report.deal_ticket = trade_engine.ResultDeal();
   report.executor_retcode = (int)trade_engine.ResultRetcode();
   report.executor_retmsg = trade_engine.ResultRetcodeDescription();
   PushExecutionReport(report);


   return true;
  }

//----------------------- helper --------------------------------
enum ENUM_SYMBOL_TYPE
  {
   SYMBOL_TYPE_UNKNOWN = 0,
   SYMBOL_TYPE_FOREX,
   SYMBOL_TYPE_CRYPTO,
   SYMBOL_TYPE_METALS
  };

ENUM_SYMBOL_TYPE GetSymbolType(const string symbol)
  {
   string sym = symbol;
   StringToUpper(sym);

   // Crypto
   if(StringFind(sym, "BTC") >= 0 ||
      StringFind(sym, "ETH") >= 0 ||
      StringFind(sym, "XRP") >= 0 ||
      StringFind(sym, "ADA") >= 0 ||
      StringFind(sym, "DOGE") >= 0 ||
      StringFind(sym, "LTC") >= 0 ||
      StringFind(sym, "SOL") >= 0 ||
      StringFind(sym, "BNB") >= 0)
      return SYMBOL_TYPE_CRYPTO;

   // Metals
   if(StringFind(sym, "XAUUSD") >= 0 ||
      StringFind(sym, "XAGUSD") >= 0 ||
      StringFind(sym, "GOLD") >= 0 ||
      StringFind(sym, "SILVER") >= 0)
      return SYMBOL_TYPE_METALS;

   return SYMBOL_TYPE_FOREX;
  }
//--------------------------------------------------------------
double ParseInitialSLFromComment(const string comment)
  {
   int pos = StringFind(comment, "|ISL=");
   if(pos < 0)
      return 0.0;

   string val = StringSubstr(comment, pos + 5);
   // اگر بعدش pipe دیگه‌ای بود، فقط تا اون بگیر
   int next_pipe = StringFind(val, "|");
   if(next_pipe >= 0)
      val = StringSubstr(val, 0, next_pipe);

   return StringToDouble(val);
  }

//--------------------------------------------------------------
double CalculateInitialRiskFromCurrentSL(const double open_price, const double current_sl)
  {
   if(current_sl <= 0.0)
      return 0.0;

   return MathAbs(open_price - current_sl);
  }

//-----------------------------------------------------------------------------
void ManageActivePositions()
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      string symbol = PositionGetSymbol(i);
      if(symbol == "")
         continue;

      if(!PositionSelect(symbol))
         continue;

      long magic = PositionGetInteger(POSITION_MAGIC);
      if(magic != InpMagicNumber)
         continue;

      string comment = PositionGetString(POSITION_COMMENT);
      string _parts[];
StringSplit(comment, '|', _parts);
ulong setup_id = (ArraySize(_parts) > 0) ? (ulong)StringToInteger(_parts[0]) : 0;
      if(setup_id == 0)
         continue;

      ulong position_ticket = (ulong)PositionGetInteger(POSITION_TICKET);
      long position_type = PositionGetInteger(POSITION_TYPE);
      double volume = PositionGetDouble(POSITION_VOLUME);
      double open_price = PositionGetDouble(POSITION_PRICE_OPEN);
      double current_sl = PositionGetDouble(POSITION_SL);
      double current_tp = PositionGetDouble(POSITION_TP);
      double bid = SymbolInfoDouble(symbol, SYMBOL_BID);
      double ask = SymbolInfoDouble(symbol, SYMBOL_ASK);
      double current_price = (position_type == POSITION_TYPE_BUY ? bid : ask);

      double pip = PipSize(symbol);
      double profit_distance = 0.0;

      if(position_type == POSITION_TYPE_BUY)
         profit_distance = current_price - open_price;
      else if(position_type == POSITION_TYPE_SELL)
         profit_distance = open_price - current_price;
      else
         continue;

      // ------------------------------------------------------------
      // Hybrid mode detection
      // Forex      -> pip-based
      // Crypto/Metals -> R-based
      // ------------------------------------------------------------
      ENUM_SYMBOL_TYPE sym_type = GetSymbolType(symbol);
      bool use_r_based = (InpUseRBasedManagement &&
                          (sym_type == SYMBOL_TYPE_CRYPTO || sym_type == SYMBOL_TYPE_METALS));

      // ------------------------------------------------------------
      // Trigger/lock calculation
      // ------------------------------------------------------------
      double tp1_trigger = 0.0;
      double break_even_trigger = 0.0;
      double break_even_lock = 0.0;
      double risk_free_trigger = 0.0;
      double risk_free_lock = 0.0;
      double initial_risk = 0.0;

     if(use_r_based)
  {
   double initial_sl = ParseInitialSLFromComment(comment);
   // اگر ISL در comment نبود (پوزیشن‌های قدیمی)، از current_sl فقط بار اول fallback می‌کنیم
   if(initial_sl <= 0.0)
      initial_sl = current_sl;

   initial_risk = MathAbs(open_price - initial_sl);

   if(initial_risk <= 0.0)
     {
      tp1_trigger        = InpPartialStep * pip;
      break_even_trigger = InpBreakEvenStep * pip;
      break_even_lock    = InpBreakEvenLock * pip;
      risk_free_trigger  = InpRiskFreeStep * pip;
      risk_free_lock     = InpRiskFreeLock * pip;
      use_r_based = false;
     }
   else
     {
      tp1_trigger        = initial_risk * InpTP1TriggerR;
      break_even_trigger = initial_risk * InpBreakEvenTriggerR;
      break_even_lock    = initial_risk * InpBreakEvenLockR;
      risk_free_trigger  = initial_risk * InpRiskFreeTriggerR;
      risk_free_lock     = initial_risk * InpRiskFreeLockR;
     }
  }

      else
        {
         tp1_trigger        = InpPartialStep * pip;
         break_even_trigger = InpBreakEvenStep * pip;
         break_even_lock    = InpBreakEvenLock * pip;
         risk_free_trigger  = InpRiskFreeStep * pip;
         risk_free_lock     = InpRiskFreeLock * pip;
        }

      bool tp1_reached = (profit_distance >= tp1_trigger);
      bool tp1_done    = GetTrackedTP1Done(setup_id);   // ← از آرایه حافظه، نه comment
      // ------------------------------------------------------------
      // TP1 Partial Close
      // Forex      -> pip trigger
      // Crypto/Metals -> R trigger
      // ------------------------------------------------------------
      if(InpUsePartialTP && tp1_reached && !tp1_done)
        {
         double partial_close_volume = NormalizeVolumeBySymbol(symbol, volume * (InpPartialPct / 100.0));
         double volume_min = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
         double remain_volume = NormalizeVolumeBySymbol(symbol, volume - partial_close_volume);

         bool valid_partial = (partial_close_volume >= volume_min);
         bool valid_remain  = (remain_volume == 0.0 || remain_volume >= volume_min);

         if(ExecutePartialTP(setup_id, symbol, position_ticket, volume,
                    partial_close_volume, current_sl, current_tp, comment))
  {
   SetTrackedTP1Done(setup_id);   // ← ثبت TP1 در حافظه
   continue;
  }
        }

      // جدید - درست
// BE/RF فقط وقتی باز می‌شه که:
// 1. partial واقعاً اجرا شده (و با continue خارج شدیم - پس اینجا نمی‌رسیم)
// 2. partial غیرفعال است (InpUsePartialTP == false)
// 3. partial ممکن نبود به خاطر volume (valid_partial || valid_remain false بود)
if(tp1_reached && !tp1_done)
  {
   bool partial_not_applicable = !InpUsePartialTP ||
                                 (NormalizeVolumeBySymbol(symbol, volume * (InpPartialPct / 100.0)) <
                                  SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN));
   if(partial_not_applicable)
      tp1_done = true;
  }

      // ------------------------------------------------------------
      // Break-even / Risk-free
      // - فقط بعد از TP1
      // - RF اولویت بالاتر از BE
      // - Forex: pip-based
      // - Crypto/Metals: R-based
      // ------------------------------------------------------------
      if((InpUseBreakEven || InpUseRiskFree) && tp1_done)
        {
         double new_sl = current_sl;
         bool should_move_sl = false;
         ENUM_MANAGEMENT_ACTION management_action = MANAGE_NONE;
         string management_note = "";

         if(position_type == POSITION_TYPE_BUY)
           {
            double break_even_sl = open_price + break_even_lock;
            double risk_free_sl = open_price + risk_free_lock;

            if(InpUseRiskFree &&
               profit_distance >= risk_free_trigger &&
               (current_sl == 0.0 || current_sl < risk_free_sl))
              {
               new_sl = risk_free_sl;
               should_move_sl = true;
               management_action = MANAGE_RISK_FREE;
               management_note = (use_r_based ?
                                  "R-based risk-free SL update applied after TP1" :
                                  "pip-based risk-free SL update applied after TP1");
              }
            else if(InpUseBreakEven &&
                    profit_distance >= break_even_trigger &&
                    (current_sl == 0.0 || current_sl < break_even_sl))
              {
               new_sl = break_even_sl;
               should_move_sl = true;
               management_action = MANAGE_BREAK_EVEN;
               management_note = (use_r_based ?
                                  "R-based break-even SL update applied after TP1" :
                                  "pip-based break-even SL update applied after TP1");
              }
           }
         else if(position_type == POSITION_TYPE_SELL)
           {
            double break_even_sl = open_price - break_even_lock;
            double risk_free_sl = open_price - risk_free_lock;

            if(InpUseRiskFree &&
               profit_distance >= risk_free_trigger &&
               (current_sl == 0.0 || current_sl > risk_free_sl))
              {
               new_sl = risk_free_sl;
               should_move_sl = true;
               management_action = MANAGE_RISK_FREE;
               management_note = (use_r_based ?
                                  "R-based risk-free SL update applied after TP1" :
                                  "pip-based risk-free SL update applied after TP1");
              }
            else if(InpUseBreakEven &&
                    profit_distance >= break_even_trigger &&
                    (current_sl == 0.0 || current_sl > break_even_sl))
              {
               new_sl = break_even_sl;
               should_move_sl = true;
               management_action = MANAGE_BREAK_EVEN;
               management_note = (use_r_based ?
                                  "R-based break-even SL update applied after TP1" :
                                  "pip-based break-even SL update applied after TP1");
              }
           }

         if(should_move_sl)
           {
            if(trade_engine.PositionModify(symbol, new_sl, current_tp))
              {
               TradeExecutionReport report;
               InitExecutionReport(report,
                                   setup_id,
                                   EXEC_EVENT_MANAGED,
                                   STATE_ACTIVE);

               report.position_ticket = position_ticket;
               report.sl = new_sl;
               report.tp = current_tp;
               report.management_action = management_action;
               report.note = management_note;
               PushExecutionReport(report);

               // برای جلوگیری از استفاده از SL قدیمی در ادامه همین تیک
               current_sl = new_sl;
            }
           }
        }

      // ------------------------------------------------------------
      // Trailing TP
      // فعلاً برای همه نمادها pip-based نگه داشته شده
      // ------------------------------------------------------------
      if(InpTrailingTP)
        {
         double new_tp = current_tp;
         bool should_move_tp = false;

         if(position_type == POSITION_TYPE_BUY)
           {
            double candidate_tp = current_price + InpTrailingStep * pip;

            if(current_tp == 0.0 || candidate_tp > current_tp)
              {
               new_tp = candidate_tp;
               should_move_tp = true;
              }
           }
         else if(position_type == POSITION_TYPE_SELL)
           {
            double candidate_tp = current_price - InpTrailingStep * pip;

            if(current_tp == 0.0 || candidate_tp < current_tp)
              {
               new_tp = candidate_tp;
               should_move_tp = true;
              }
           }

         if(should_move_tp)
           {
            if(trade_engine.PositionModify(symbol, current_sl, new_tp))
              {
               TradeExecutionReport report;
               InitExecutionReport(report,
                                   setup_id,
                                   EXEC_EVENT_MANAGED,
                                   STATE_ACTIVE);

               report.position_ticket = position_ticket;
               report.sl = current_sl;
               report.tp = new_tp;
               report.management_action = MANAGE_TP_UPDATE;
               report.note = (use_r_based ?
                              "trailing TP update applied (pip-based trailing on R-managed symbol)" :
                              "trailing TP update applied");
               PushExecutionReport(report);
              }
           }
        }
     }
  }

//+------------------------------------------------------------------+
//| تابع کمکی جهت تایید اصالت پوزیشن برای بازیابی پس از قطع اتصال سیستم|
//+------------------------------------------------------------------+
bool IsSetupAlreadyExecuted(ulong setup_id)
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      string pos_symbol = PositionGetSymbol(i);
      if(pos_symbol == "")
         continue;

      if(!PositionSelect(pos_symbol))
         continue;

      long magic = PositionGetInteger(POSITION_MAGIC);
      if(magic != InpMagicNumber)
         continue;

      string comment = PositionGetString(POSITION_COMMENT);
      if(IsSetupCommentMatch(comment, setup_id))
         return true;
     }

   return false;
  }
