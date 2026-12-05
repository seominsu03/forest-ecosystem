// Events visible to the user: weather, one summary per strike, and extinction.
// Individual deaths remain in PopulationDataSource for graphs, not in this list.
class TimelineEntry {
  final long step, order;
  final String text;
  TimelineEntry(long step,long order,String text){this.step=step;this.order=order;this.text=text;}
}

class EventTimeline {
  final ArrayList<TimelineEntry> entries=new ArrayList<TimelineEntry>();
  final EnumMap<Species,Integer> counts=new EnumMap<Species,Integer>(Species.class);
  final EnumSet<Species> extinct=EnumSet.noneOf(Species.class);
  final String[] names;
  long generation=-1;
  long runId=-1,lastNotice=-1,lastPopulation=-1,order;
  int scrollOffset;
  TimelineEntry latestStrike;
  EventTimeline(String[] names){this.names=names;}

  void update(SimulationSnapshot snapshot,ViewDataSource source){
    long currentGeneration=source instanceof SimulationNoticeDataSource?((SimulationNoticeDataSource)source).noticeGeneration():0;
    if(runId!=snapshot.runId || generation!=currentGeneration){
      generation=currentGeneration;
      entries.clear();counts.clear();extinct.clear();scrollOffset=0;latestStrike=null;
      lastNotice=lastPopulation=-1;order=0;runId=snapshot.runId;
      PopulationInitialState initial=source instanceof PopulationDataSource?((PopulationDataSource)source).initialPopulation():null;
      counts.putAll(initial!=null && initial.runId==runId?initial.populationCounts:snapshot.populationCounts);
    }
    if(source instanceof SimulationNoticeDataSource){
      for(SimulationNotice notice:((SimulationNoticeDataSource)source).simulationNoticesAfter(lastNotice)){
        if(notice.runId!=runId || notice.id<=lastNotice || notice.step>snapshot.step)continue;
        lastNotice=notice.id;
        if(notice.type==NoticeType.WEATHER){
          add(notice.step,"날씨 변경 · "+(notice.weather==WeatherType.RAIN?"비":"맑음"));
        }else{
          String victims="";
          for(Species species:Species.values()){
            int n=notice.lightning.victims.get(species);
            if(n>0)victims+=(victims.length()>0?" · ":"")+names[species.ordinal()]+" "+n+"마리";
          }
          String message=victims.length()==0?"낙뢰 발생 · 사망 없음":"낙뢰 사망 · "+victims;
          add(notice.step,message);
          latestStrike=new TimelineEntry(notice.step,order,message);
        }
      }
    }
    if(source instanceof PopulationDataSource){
      for(PopulationEvent event:((PopulationDataSource)source).populationEventsAfter(lastPopulation)){
        if(event.runId!=runId || event.eventId<=lastPopulation || event.step>snapshot.step)continue;
        int before=counts.containsKey(event.species)?counts.get(event.species):0;
        int after=max(0,before+event.delta());counts.put(event.species,after);lastPopulation=event.eventId;
        if(before>0 && after==0 && !extinct.contains(event.species)){
          extinct.add(event.species);add(event.step,names[event.species.ordinal()]+" 멸종 · 0마리");
        }
      }
    }
  }

  void add(long step,String text){
    entries.add(new TimelineEntry(step,++order,text));
    Collections.sort(entries,new java.util.Comparator<TimelineEntry>(){
      public int compare(TimelineEntry a,TimelineEntry b){int c=Long.compare(a.step,b.step);return c!=0?c:Long.compare(a.order,b.order);}
    });
    if(scrollOffset>0)scrollOffset++;
  }
  void drawToast(long step) {
    if(latestStrike==null || step<latestStrike.step || (step-latestStrike.step)*EcosystemConfig.STEP_SECONDS>=2)return;
    pushStyle();noStroke();fill(32,49,57,225);rect(20,686,570,40,5);
    fill(245,242,220);textAlign(LEFT,CENTER);textSize(12);text(latestStrike.text,31,706);popStyle();
  }
  void wheel(float count){scrollOffset=constrain(scrollOffset+(int)Math.signum(count),0,max(0,entries.size()-6));}
  void draw(){
    pushStyle();textAlign(LEFT,TOP);fill(38,64,46);textSize(19);text("이벤트",920,134);
    textSize(11);text("날씨 · 낙뢰 피해 · 종별 멸종",920,166);
    if(entries.isEmpty()){fill(92,106,86);text("아직 기록된 이벤트가 없습니다.",920,214);}
    scrollOffset=constrain(scrollOffset,0,max(0,entries.size()-6));
    for(int row=0;row<6;row++){
      int index=entries.size()-1-scrollOffset-row;if(index<0)break;
      TimelineEntry entry=entries.get(index);float y=199+row*78;
      noStroke();fill(232,237,224);rect(914,y,274,70,4);
      fill(81,101,77);textSize(10);
      text(nf((float)(entry.step/(double)EcosystemConfig.DAY_STEPS),1,2)+"일 · "+nf((float)(entry.step*EcosystemConfig.STEP_SECONDS),1,2)+"초",923,y+8);
      fill(35,60,42);textSize(12);text(entry.text,923,y+27,255,39);
    }
    fill(87,103,80);textSize(10);
    text("최신 순 · 휠로 이전 기록 보기 ("+entries.size()+"건)\n일반 개체 사망은 표시하지 않습니다.\n초기화·새 실행 시 기록을 비웁니다.",920,684);
    popStyle();
  }
}
