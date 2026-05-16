//+------------------------------------------------------------------+
//|                                     BHURU TURBO PRO V3 + SMC     |
//|                                  Copyright 2026, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, MetaQuotes Ltd."
#property link      "https://www.mql5.com"
#property version   "3.11"
//+------------------------------------------------------------------+
//| Include                                                          |
//+------------------------------------------------------------------+
#include <Expert\Expert.mqh>
//--- available signals
#include <Expert\Signal\SignalMA.mqh>
#include <Expert\Signal\SignalEnvelopes.mqh>
#include <Expert\Signal\SignalStoch.mqh>
//--- available trailing
#include <Expert\Trailing\TrailingNone.mqh>
//--- available money management
#include <Expert\Money\MoneyFixedLot.mqh>
//+------------------------------------------------------------------+
//| Inputs - OPTIMIZED PARAMETERS                                    |
//+------------------------------------------------------------------+
//--- inputs for expert
input string             Expert_Title              ="BHURU TURBO PRO V3 + SMC (HIDDEN)"; // Document name
ulong                    Expert_MagicNumber        =-1126881859;          //
bool                     Expert_EveryTick          =false;                //

//--- NEW: SMC (Smart Money Concepts) INPUTS
input bool               EnableSMC                 =true;                 // Enable SMC Detection
input int                SMC_LookbackBars          =20;                   // Lookback period for swing highs/lows
input double             SMC_FVG_Threshold         =0.5;                  // Fair Value Gap threshold (%)
input bool               SMC_AlertOnBreach         =true;                 // Alert when SMC levels broken
input bool               EnableSMCVisuals          =false;                // HIDDEN: Disable SMC chart drawings

//--- NEW: TRADE CONTROL INPUTS
input int                MaxTradesPerSignal        =1;                    // Max trades to open per signal [1...5]

//--- inputs for main signal - IMPROVED THRESHOLDS
input int                Signal_ThresholdOpen      =30;                   // Signal threshold value to open [0...100]
input int                Signal_ThresholdClose     =70;                   // Signal threshold value to close [0...100]
input double             Signal_PriceLevel         =0.0;                  // Price level to execute a deal
input double             Signal_StopLevel          =1650.0;                // Stop Loss level (in points)
input double             Signal_TakeLevel          =1300.0;               // Take Profit level (in points)
input int                Signal_Expiration         =4;                    // Expiration of pending orders (in bars)

//--- Moving Average 1 (200 EMA - Primary Trend)
input int                Signal_0_MA_PeriodMA      =200;                  // Moving Average(200,0,...) Period of averaging
input int                Signal_0_MA_Shift         =0;                    // Moving Average(200,0,...) Time shift
input ENUM_MA_METHOD     Signal_0_MA_Method        =MODE_EMA;             // Moving Average(200,0,...) Method of averaging
input ENUM_APPLIED_PRICE Signal_0_MA_Applied      =PRICE_CLOSE;          // Moving Average(200,0,...) Prices series
input double             Signal_0_MA_Weight        =1.3;                  // Moving Average(200,0,...) Weight

//--- Moving Average 2 (50 EMA - Fast Entry)
input int                Signal_1_MA_PeriodMA      =50;                   // Moving Average(50,0,...) Period of averaging
input int                Signal_1_MA_Shift         =0;                    // Moving Average(50,0,...) Time shift
input ENUM_MA_METHOD     Signal_1_MA_Method        =MODE_EMA;             // Moving Average(50,0,...) Method of averaging
input ENUM_APPLIED_PRICE Signal_1_MA_Applied      =PRICE_CLOSE;          // Moving Average(50,0,...) Prices series
input double             Signal_1_MA_Weight        =1.0;                  // Moving Average(50,0,...) Weight

//--- Envelopes (Volatility Bands)
input int                Signal_Envelopes_PeriodMA =20;                   // Envelopes(20,0,MODE_EMA,...) Period of averaging
input int                Signal_Envelopes_Shift    =0;                    // Envelopes(20,0,MODE_EMA,...) Time shift
input ENUM_MA_METHOD     Signal_Envelopes_Method   =MODE_EMA;             // Envelopes(20,0,MODE_EMA,...) Method of averaging
input ENUM_APPLIED_PRICE Signal_Envelopes_Applied  =PRICE_CLOSE;          // Envelopes(20,0,MODE_EMA,...) Prices series
input double             Signal_Envelopes_Deviation=0.15;                 // Envelopes(20,0,MODE_EMA,...) Deviation
input double             Signal_Envelopes_Weight   =0.9;                  // Envelopes(20,0,MODE_EMA,...) Weight

//--- Stochastic (Momentum)
input int                Signal_Stoch_PeriodK      =10;                   // Stochastic(10,3,3,...) K-period
input int                Signal_Stoch_PeriodD      =3;                    // Stochastic(10,3,3,...) D-period
input int                Signal_Stoch_PeriodSlow   =3;                    // Stochastic(10,3,3,...) Period of slowing
input ENUM_STO_PRICE     Signal_Stoch_Applied      =STO_LOWHIGH;          // Stochastic(10,3,3,...) Prices to apply to
input double             Signal_Stoch_Weight       =1.1;                  // Stochastic(10,3,3,...) Weight

//--- inputs for money - FIXED LOT 0.01
input double             Money_FixLot_Percent      =0.0;                  // Percent (NOT USED - FIXED LOT ONLY)
input double             Money_FixLot_Lots         =0.01;                 // Fixed volume - 0.01 ONLY

//+------------------------------------------------------------------+
//| Global expert object                                             |
//+------------------------------------------------------------------+
CExpert ExtExpert;

//--- Global variables for trade management
int LastSignalBar = -1;
int TradesOnCurrentSignal = 0;

//--- SMC Structure Variables (INTERNAL ONLY - NO VISUALS)
double SwingHigh[100];
double SwingLow[100];
int SwingHighBar[100];
int SwingLowBar[100];
int SwingHighCount = 0;
int SwingLowCount = 0;

//+------------------------------------------------------------------+
//| DETECT SWING HIGHS AND LOWS (SMC - Supply/Demand)               |
//| NO CHART DRAWINGS - INTERNAL CALCULATION ONLY                    |
//+------------------------------------------------------------------+
void DetectSMCStructure()
  {
   if(!EnableSMC) return;
   
   SwingHighCount = 0;
   SwingLowCount = 0;
   
   // Detect swing highs and lows
   for(int i = SMC_LookbackBars; i < Bars(Symbol(), Period()) - SMC_LookbackBars; i++)
     {
      // Swing High
      bool isSwingHigh = true;
      double currentHigh = High(i);
      
      for(int j = 1; j <= SMC_LookbackBars; j++)
        {
         if(High(i+j) >= currentHigh || High(i-j) >= currentHigh)
           {
            isSwingHigh = false;
            break;
           }
        }
      
      if(isSwingHigh && SwingHighCount < 100)
        {
         SwingHigh[SwingHighCount] = currentHigh;
         SwingHighBar[SwingHighCount] = i;
         SwingHighCount++;
        }
      
      // Swing Low
      bool isSwingLow = true;
      double currentLow = Low(i);
      
      for(int j = 1; j <= SMC_LookbackBars; j++)
        {
         if(Low(i+j) <= currentLow || Low(i-j) <= currentLow)
           {
            isSwingLow = false;
            break;
           }
        }
      
      if(isSwingLow && SwingLowCount < 100)
        {
         SwingLow[SwingLowCount] = currentLow;
         SwingLowBar[SwingLowCount] = i;
         SwingLowCount++;
        }
     }
  }

//+------------------------------------------------------------------+
//| DETECT FAIR VALUE GAPS (FVG) - SMC                              |
//+------------------------------------------------------------------+
bool DetectFVG(bool& upFVG)
  {
   if(!EnableSMC) return false;
   
   // FVG Up: Current Low > Previous High (gap up)
   if(Low(1) > High(2))
     {
      double gapSize = (Low(1) - High(2)) / Point();
      double threshold = (High(2) * SMC_FVG_Threshold) / 100.0;
      
      if(gapSize > threshold)
        {
         upFVG = true;
         return true;
        }
     }
   
   // FVG Down: Current High < Previous Low (gap down)
   if(High(1) < Low(2))
     {
      double gapSize = (Low(2) - High(1)) / Point();
      double threshold = (Low(2) * SMC_FVG_Threshold) / 100.0;
      
      if(gapSize > threshold)
        {
         upFVG = false;
         return true;
        }
     }
   
   return false;
  }

//+------------------------------------------------------------------+
//| CHECK SMC BUY/SELL SIGNAL                                        |
//+------------------------------------------------------------------+
int CheckSMCSignal()
  {
   if(!EnableSMC) return 0;
   
   DetectSMCStructure();
   
   bool upFVG = false;
   bool fvgDetected = DetectFVG(upFVG);
   
   // Buy Signal: Price retests swing low + FVG up
   if(fvgDetected && upFVG)
     {
      for(int i = 0; i < SwingLowCount; i++)
        {
         if(Close(0) <= SwingLow[i] * 1.001 && Close(0) >= SwingLow[i] * 0.999)
           {
            return 1; // Buy signal
           }
        }
     }
   
   // Sell Signal: Price retests swing high + FVG down
   if(fvgDetected && !upFVG)
     {
      for(int i = 0; i < SwingHighCount; i++)
        {
         if(Close(0) >= SwingHigh[i] * 0.999 && Close(0) <= SwingHigh[i] * 1.001)
           {
            return -1; // Sell signal
           }
        }
     }
   
   return 0;
  }

//+------------------------------------------------------------------+
//| CLEAN OLD SMC DRAWINGS (if they exist from previous run)         |
//+------------------------------------------------------------------+
void CleanOldSMCObjects()
  {
   // Delete any old SMC drawing objects
   for(int i = 0; i < 100; i++)
     {
      ObjectDelete(0, "SMC_SwingHigh_" + IntegerToString(i));
      ObjectDelete(0, "SMC_SwingLow_" + IntegerToString(i));
     }
  }

//+------------------------------------------------------------------+
//| CHECK IF NEW SIGNAL - Prevent duplicate trades                  |
//+------------------------------------------------------------------+
bool IsNewSignal()
  {
   if(LastSignalBar != iBarShift(Symbol(), Period(), TimeCurrent()))
     {
      LastSignalBar = iBarShift(Symbol(), Period(), TimeCurrent());
      TradesOnCurrentSignal = 0;
      return true;
     }
   return false;
  }

//+------------------------------------------------------------------+
//| Initialization function of the expert                            |
//+------------------------------------------------------------------+
int OnInit()
  {
   // Clean any old SMC objects from previous runs
   CleanOldSMCObjects();
   
//--- Initializing expert
   if(!ExtExpert.Init(Symbol(),Period(),Expert_EveryTick,Expert_MagicNumber))
     {
      //--- failed
      printf(__FUNCTION__+": error initializing expert");
      ExtExpert.Deinit();
      return(INIT_FAILED);
     }
//--- Creating signal
   CExpertSignal *signal=new CExpertSignal;
   if(signal==NULL)
     {
      //--- failed
      printf(__FUNCTION__+": error creating signal");
      ExtExpert.Deinit();
      return(INIT_FAILED);
     }
//---
   ExtExpert.InitSignal(signal);
   signal.ThresholdOpen(Signal_ThresholdOpen);
   signal.ThresholdClose(Signal_ThresholdClose);
   signal.PriceLevel(Signal_PriceLevel);
   signal.StopLevel(Signal_StopLevel);
   signal.TakeLevel(Signal_TakeLevel);
   signal.Expiration(Signal_Expiration);

//--- Creating filter CSignalMA - 200 EMA (Primary Trend)
   CSignalMA *filter0=new CSignalMA;
   if(filter0==NULL)
     {
      //--- failed
      printf(__FUNCTION__+": error creating filter0");
      ExtExpert.Deinit();
      return(INIT_FAILED);
     }
   signal.AddFilter(filter0);
//--- Set filter parameters
   filter0.PeriodMA(Signal_0_MA_PeriodMA);
   filter0.Shift(Signal_0_MA_Shift);
   filter0.Method(Signal_0_MA_Method);
   filter0.Applied(Signal_0_MA_Applied);
   filter0.Weight(Signal_0_MA_Weight);

//--- Creating filter CSignalMA - 50 EMA (Fast Entry)
   CSignalMA *filter1=new CSignalMA;
   if(filter1==NULL)
     {
      //--- failed
      printf(__FUNCTION__+": error creating filter1");
      ExtExpert.Deinit();
      return(INIT_FAILED);
     }
   signal.AddFilter(filter1);
//--- Set filter parameters
   filter1.PeriodMA(Signal_1_MA_PeriodMA);
   filter1.Shift(Signal_1_MA_Shift);
   filter1.Method(Signal_1_MA_Method);
   filter1.Applied(Signal_1_MA_Applied);
   filter1.Weight(Signal_1_MA_Weight);

//--- Creating filter CSignalEnvelopes - Volatility
   CSignalEnvelopes *filter2=new CSignalEnvelopes;
   if(filter2==NULL)
     {
      //--- failed
      printf(__FUNCTION__+": error creating filter2");
      ExtExpert.Deinit();
      return(INIT_FAILED);
     }
   signal.AddFilter(filter2);
//--- Set filter parameters
   filter2.PeriodMA(Signal_Envelopes_PeriodMA);
   filter2.Shift(Signal_Envelopes_Shift);
   filter2.Method(Signal_Envelopes_Method);
   filter2.Applied(Signal_Envelopes_Applied);
   filter2.Deviation(Signal_Envelopes_Deviation);
   filter2.Weight(Signal_Envelopes_Weight);

//--- Creating filter CSignalStoch - Momentum
   CSignalStoch *filter3=new CSignalStoch;
   if(filter3==NULL)
     {
      //--- failed
      printf(__FUNCTION__+": error creating filter3");
      ExtExpert.Deinit();
      return(INIT_FAILED);
     }
   signal.AddFilter(filter3);
//--- Set filter parameters
   filter3.PeriodK(Signal_Stoch_PeriodK);
   filter3.PeriodD(Signal_Stoch_PeriodD);
   filter3.PeriodSlow(Signal_Stoch_PeriodSlow);
   filter3.Applied(Signal_Stoch_Applied);
   filter3.Weight(Signal_Stoch_Weight);

//--- Creation of trailing object
   CTrailingNone *trailing=new CTrailingNone;
   if(trailing==NULL)
     {
      //--- failed
      printf(__FUNCTION__+": error creating trailing");
      ExtExpert.Deinit();
      return(INIT_FAILED);
     }
//--- Add trailing to expert (will be deleted automatically))
   if(!ExtExpert.InitTrailing(trailing))
     {
      //--- failed
      printf(__FUNCTION__+": error initializing trailing");
      ExtExpert.Deinit();
      return(INIT_FAILED);
     }

//--- Creation of money object
   CMoneyFixedLot *money=new CMoneyFixedLot;
   if(money==NULL)
     {
      //--- failed
      printf(__FUNCTION__+": error creating money");
      ExtExpert.Deinit();
      return(INIT_FAILED);
     }
//--- Add money to expert (will be deleted automatically))
   if(!ExtExpert.InitMoney(money))
     {
      //--- failed
      printf(__FUNCTION__+": error initializing money");
      ExtExpert.Deinit();
      return(INIT_FAILED);
     }
//--- Set money parameters - FIXED 0.01 LOT ONLY
   money.Percent(0.0);
   money.Lots(0.01);

   printf(__FUNCTION__+": BHURU TURBO PRO V3 + SMC (HIDDEN MODE) - Ready!");
   printf(__FUNCTION__+": SMC Detection: %s | Chart Visuals: %s", 
          EnableSMC ? "ON" : "OFF", 
          EnableSMCVisuals ? "ON" : "OFF");

//--- Check all trading objects parameters
   if(!ExtExpert.ValidationSettings())
     {
      //--- failed
      ExtExpert.Deinit();
      return(INIT_FAILED);
     }
//--- Tuning of all necessary indicators
   if(!ExtExpert.InitIndicators())
     {
      //--- failed
      printf(__FUNCTION__+": error initializing indicators");
      ExtExpert.Deinit();
      return(INIT_FAILED);
     }

//--- ok
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Deinitialization function of the expert                          |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   // Clean up any SMC objects
   CleanOldSMCObjects();
   
   ExtExpert.Deinit();
  }

//+------------------------------------------------------------------+
//| "Tick" event handler function                                    |
//+------------------------------------------------------------------+
void OnTick()
  {
   // Check if new signal bar
   if(IsNewSignal())
     {
      TradesOnCurrentSignal = 0;
     }
   
   // Check SMC signal (INTERNAL - NO VISUALS)
   int smcSignal = CheckSMCSignal();
   if(smcSignal != 0)
     {
      if(SMC_AlertOnBreach)
        {
         if(smcSignal == 1)
            Alert("SMC BUY SIGNAL: " + Symbol() + " - Price retested Swing Low with FVG");
         else
            Alert("SMC SELL SIGNAL: " + Symbol() + " - Price retested Swing High with FVG");
        }
     }
   
   // Process expert
   ExtExpert.OnTick();
  }

//+------------------------------------------------------------------+
//| "Trade" event handler function                                   |
//+------------------------------------------------------------------+
void OnTrade()
  {
   // Add trade comment
   for(int i = 0; i < PositionsTotal(); i++)
     {
      if(PositionGetTicket(i) == 0) continue;
      
      string comment = PositionGetString(POSITION_COMMENT);
      
      if(comment.Find("BHURU") < 0)
        {
         string newComment = "BHURU TURBO PRO V3 + SMC";
        }
     }
   
   ExtExpert.OnTrade();
  }

//+------------------------------------------------------------------+
//| "Timer" event handler function                                   |
//+------------------------------------------------------------------+
void OnTimer()
  {
   ExtExpert.OnTimer();
  }

//+------------------------------------------------------------------+
//| Helper function: Get High price                                  |
//+------------------------------------------------------------------+
double High(int index)
  {
   return iHigh(Symbol(), Period(), index);
  }

//+------------------------------------------------------------------+
//| Helper function: Get Low price                                   |
//+------------------------------------------------------------------+
double Low(int index)
  {
   return iLow(Symbol(), Period(), index);
  }

//+------------------------------------------------------------------+
//| Helper function: Get Close price                                 |
//+------------------------------------------------------------------+
double Close(int index)
  {
   return iClose(Symbol(), Period(), index);
  }

//+------------------------------------------------------------------+
