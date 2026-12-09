enum TimelineCategory { ALL, BIRTH, DEATH, DISASTER, WEATHER, LIGHTNING, EXTINCTION }

// Events visible to the user: weather, one summary per strike, and extinction.
// Birth/death records are also shown with their simulation timestamps.
class TimelineEntry {
  final long step, order;
  final String text;
  final TimelineCategory category;
  TimelineEntry(long step,long order,TimelineCategory category,String text){this.step=step;this.order=order;this.category=category;this.text=text;}
}

class EventTimeline {
  final ArrayList<TimelineEntry> entries=new ArrayList<TimelineEntry>();
  final EnumMap<Species,Integer> counts=new EnumMap<Species,Integer>(Species.class);
  final EnumSet<Species> extinct=EnumSet.noneOf(Species.class);
  final String[] names;
  long generation=-1;
  long runId=-1,lastNotice=-1,lastPopulation=-1,order;
  int scrollOffset;
  TimelineCategory filter=TimelineCategory.ALL;
  final String[] filterNames={"전체","번식","사망","재해","날씨","낙뢰","멸종"};
  int pressedFilter=-1;
  float filterPressX,filterPressY;
  TimelineEntry latestStrike;
  final ArrayList<TimelineEntry> extinctionQueue=new ArrayList<TimelineEntry>();
  boolean hadAnimals, extinctionSummaryShown;
  volatile int extinctionWindowVersion;
  javax.swing.JDialog extinctionWindow;
  javax.swing.JTextArea extinctionMessages;
  EventTimeline(String[] names){this.names=names;}

  void update(SimulationSnapshot snapshot,ViewDataSource source){
    long currentGeneration=source instanceof SimulationNoticeDataSource?((SimulationNoticeDataSource)source).noticeGeneration():0;
    if(runId!=snapshot.runId || generation!=currentGeneration){
      generation=currentGeneration;
      entries.clear();counts.clear();extinct.clear();scrollOffset=0;latestStrike=null;pressedFilter=-1;filter=TimelineCategory.ALL;
      extinctionQueue.clear();hadAnimals=false;extinctionSummaryShown=false;closeExtinctionWindow();
      lastNotice=lastPopulation=-1;order=0;runId=snapshot.runId;
      PopulationInitialState initial=source instanceof PopulationDataSource?((PopulationDataSource)source).initialPopulation():null;
      counts.putAll(initial!=null && initial.runId==runId?initial.populationCounts:snapshot.populationCounts);
      for(Integer count:counts.values())if(count>0)hadAnimals=true;
    }
    if(source instanceof SimulationNoticeDataSource){
      for(SimulationNotice notice:((SimulationNoticeDataSource)source).simulationNoticesAfter(lastNotice)){
        if(notice.runId!=runId || notice.id<=lastNotice || notice.step>snapshot.step)continue;
        lastNotice=notice.id;
        if(notice.type==NoticeType.WEATHER){
          add(notice.step,TimelineCategory.WEATHER,"날씨 변경 · "+(notice.weather==WeatherType.RAIN?"비":"맑음"));
        }else if(notice.type==NoticeType.DISASTER_STARTED || notice.type==NoticeType.DISASTER_ENDED){
          String name=notice.disaster.type==DisasterType.WILDFIRE?"산불":"가뭄";
          String detail=notice.type==NoticeType.DISASTER_STARTED?" 발생":" 종료";
          if(notice.type==NoticeType.DISASTER_STARTED && notice.disaster.type==DisasterType.WILDFIRE)
            detail+=" · 육지 ("+nf(notice.disaster.centerX,1,1)+", "+nf(notice.disaster.centerY,1,1)+")";
          add(notice.step,TimelineCategory.DISASTER,name+detail);
        }else{
          String victims="";
          for(Species species:Species.values()){
            int n=notice.lightning.victims.get(species);
            if(n>0)victims+=(victims.length()>0?" · ":"")+names[species.ordinal()]+" "+n+"마리";
          }
          String message=victims.length()==0?"낙뢰 발생 · 사망 없음":"낙뢰 사망 · "+victims;
          add(notice.step,TimelineCategory.LIGHTNING,message);
          latestStrike=new TimelineEntry(notice.step,order,TimelineCategory.LIGHTNING,message);
        }
      }
    }
    if(source instanceof PopulationDataSource){
      for(PopulationEvent event:((PopulationDataSource)source).populationEventsAfter(lastPopulation)){
        if(event.runId!=runId || event.eventId<=lastPopulation || event.step>snapshot.step)continue;
        int before=counts.containsKey(event.species)?counts.get(event.species):0;
        int after=max(0,before+event.delta());counts.put(event.species,after);lastPopulation=event.eventId;
        if(event.type==PopulationEventType.BIRTH)add(event.step,TimelineCategory.BIRTH,"번식 · "+names[event.species.ordinal()]+" 1마리 출생");
        else add(event.step,TimelineCategory.DEATH,"사망 · "+names[event.species.ordinal()]+" 1마리 · "+deathCauseName(event.deathCause));
        if(before>0 && after==0 && !extinct.contains(event.species)){
          extinct.add(event.species);
          String message=names[event.species.ordinal()]+" 멸종 · 0마리";
          add(event.step,TimelineCategory.EXTINCTION,message);
          // Individual extinctions stay in the event timeline; no separate window yet.
        }
      }
    }
    int total=0;
    for(Integer count:snapshot.populationCounts.values())total+=count;
    if(total>0)hadAnimals=true;
    if(hadAnimals && total==0 && !extinctionSummaryShown && snapshot.state!=SimulationState.READY) {
      extinctionSummaryShown=true;
      long lastExtinction=0;
      for(TimelineEntry entry:entries)if(entry.category==TimelineCategory.EXTINCTION)
        lastExtinction=maxStep(lastExtinction,entry.step);
      extinctionQueue.add(new TimelineEntry(lastExtinction,order,TimelineCategory.EXTINCTION,"모든 동물이 멸종했습니다 · 총 0마리"));
      // entries are already sorted by simulation step, then event order.
      int rank=0;
      for(TimelineEntry entry:entries)if(entry.category==TimelineCategory.EXTINCTION)
        extinctionQueue.add(new TimelineEntry(entry.step,entry.order,entry.category,(++rank)+". "+entry.text));
    }
  }
  long maxStep(long a,long b){return a>b?a:b;}

  String deathCauseName(DeathCause cause) {
    if(cause==null)return "원인 미제공";
    switch(cause){
      case PREDATION:return "포식";
      case STARVATION:return "굶주림";
      case OLD_AGE:return "수명 도달";
      case WILDFIRE:return "산불";
      case LIGHTNING:return "낙뢰";
    }
    return "원인 미제공";
  }
  void add(long step,TimelineCategory category,String text){
    entries.add(new TimelineEntry(step,++order,category,text));
    Collections.sort(entries,new java.util.Comparator<TimelineEntry>(){
      public int compare(TimelineEntry a,TimelineEntry b){int c=Long.compare(a.step,b.step);return c!=0?c:Long.compare(a.order,b.order);}
    });
    if(scrollOffset>0 && (filter==TimelineCategory.ALL || filter==category))scrollOffset++;
  }
  String extinctionTime(long step) {
    long day=step/EcosystemConfig.DAY_STEPS+1;
    int minute=(int)((step%EcosystemConfig.DAY_STEPS)*1440L/EcosystemConfig.DAY_STEPS);
    return "시뮬레이션 "+day+"일차 "+nf(minute/60,2)+":"+nf(minute%60,2)
      +" · 경과 "+nf((float)(step*EcosystemConfig.STEP_SECONDS),1,2)+"초";
  }
  void closeExtinctionWindow() {
    extinctionWindowVersion++;
    javax.swing.SwingUtilities.invokeLater(new Runnable(){public void run(){
      if(extinctionWindow!=null)extinctionWindow.dispose();
      extinctionWindow=null;extinctionMessages=null;
    }});
  }
  public void dispose(){closeExtinctionWindow();}
  void drawExtinctionNotice() {
    if(extinctionQueue.isEmpty())return;
    final StringBuilder messages=new StringBuilder();
    for(TimelineEntry entry:extinctionQueue)
      messages.append(entry.text).append("\n").append(extinctionTime(entry.step)).append("\n\n");
    for(Species species:Species.values())if(!extinct.contains(species))
      messages.append(names[species.ordinal()]).append(" · 멸종 시각 기록 없음 (시작 시 0마리인 종 포함)\n");
    extinctionQueue.clear();
    final int version=extinctionWindowVersion;
    javax.swing.SwingUtilities.invokeLater(new Runnable(){public void run(){
      if(version!=extinctionWindowVersion)return;
      boolean created=extinctionWindow==null || !extinctionWindow.isDisplayable();
      if(created) {
        extinctionWindow=new javax.swing.JDialog((java.awt.Frame)null,"생태계 · 전체 멸종 결과",false);
        extinctionWindow.setDefaultCloseOperation(javax.swing.WindowConstants.DISPOSE_ON_CLOSE);
        extinctionMessages=new javax.swing.JTextArea();
        extinctionMessages.setEditable(false);extinctionMessages.setLineWrap(true);extinctionMessages.setWrapStyleWord(true);
        extinctionMessages.setFont(new java.awt.Font("Malgun Gothic",java.awt.Font.PLAIN,15));
        extinctionMessages.setMargin(new java.awt.Insets(16,16,16,16));
        extinctionWindow.add(new javax.swing.JScrollPane(extinctionMessages),java.awt.BorderLayout.CENTER);
        javax.swing.JButton close=new javax.swing.JButton("닫기 · 알림은 진행 상태를 바꾸지 않음");
        close.setFont(new java.awt.Font("Malgun Gothic",java.awt.Font.PLAIN,13));
        close.addActionListener(new java.awt.event.ActionListener(){public void actionPerformed(java.awt.event.ActionEvent event){
          extinctionWindow.dispose();
        }});
        extinctionWindow.add(close,java.awt.BorderLayout.SOUTH);
        extinctionWindow.setSize(580,470);extinctionWindow.setLocationRelativeTo(null);
      }
      extinctionMessages.append(messages.toString());
      extinctionMessages.setCaretPosition(0);
      if(created)extinctionWindow.setVisible(true);
    }});
  }
  void drawToast(long step) {
    if(latestStrike==null || step<latestStrike.step || (step-latestStrike.step)*EcosystemConfig.STEP_SECONDS>=2)return;
    pushStyle();noStroke();fill(32,49,57,225);rect(20,686,570,40,5);
    fill(245,242,220);textAlign(LEFT,CENTER);textSize(12);text(latestStrike.text,31,706);popStyle();
  }
  ArrayList<TimelineEntry> visibleEntries(){
    ArrayList<TimelineEntry> result=new ArrayList<TimelineEntry>();
    for(TimelineEntry entry:entries)if(filter==TimelineCategory.ALL || entry.category==filter)result.add(entry);
    return result;
  }
  int filterAt(float x,float y){
    for(int i=0;i<filterNames.length;i++){
      float bx=914+(i%4)*69,by=166+(i/4)*33;
      if(x>=bx && x<bx+64 && y>=by && y<by+27)return i;
    }
    return -1;
  }
  boolean press(float x,float y){pressedFilter=filterAt(x,y);filterPressX=x;filterPressY=y;return pressedFilter>=0;}
  boolean release(float x,float y){
    int id=pressedFilter;pressedFilter=-1;if(id<0)return false;
    if(id==filterAt(x,y) && dist(x,y,filterPressX,filterPressY)<5){filter=TimelineCategory.values()[id];scrollOffset=0;}
    return true;
  }
  void wheel(float count){scrollOffset=constrain(scrollOffset+(int)Math.signum(count),0,max(0,visibleEntries().size()-5));}
  void draw(){
    pushStyle();textAlign(LEFT,TOP);fill(38,64,46);textSize(19);text("이벤트",920,134);
    for(int i=0;i<filterNames.length;i++){
      float bx=914+(i%4)*69,by=166+(i/4)*33;
      noStroke();fill(filter.ordinal()==i?color(54,91,64):color(225,230,216));rect(bx,by,64,27,4);
      fill(filter.ordinal()==i?color(255):color(40,65,46));textAlign(CENTER,CENTER);textSize(11);text(filterNames[i],bx+32,by+13.5f);
    }
    textAlign(LEFT,TOP);
    ArrayList<TimelineEntry> visible=visibleEntries();
    if(visible.isEmpty()){fill(92,106,86);textSize(12);text("이 카테고리에 기록이 없습니다.",920,250);}
    scrollOffset=constrain(scrollOffset,0,max(0,visible.size()-5));
    for(int row=0;row<5;row++){
      int index=visible.size()-1-scrollOffset-row;if(index<0)break;
      TimelineEntry entry=visible.get(index);float y=239+row*82;
      noStroke();fill(232,237,224);rect(914,y,274,74,4);
      fill(81,101,77);textSize(10);
      text(entry.category==TimelineCategory.EXTINCTION?extinctionTime(entry.step)
        :nf((float)(entry.step/(double)EcosystemConfig.DAY_STEPS),1,2)+"일 · "+nf((float)(entry.step*EcosystemConfig.STEP_SECONDS),1,2)+"초",923,y+8);
      fill(35,60,42);textSize(12);text(entry.text,923,y+27,255,43);
    }
    fill(87,103,80);textSize(10);
    text(filterNames[filter.ordinal()]+" "+visible.size()+"건 / 전체 "+entries.size()+"건\n최신 순 · 휠로 선택 카테고리의 이전 기록\n초기화·새 실행 시 기록을 비웁니다.",920,684);
    popStyle();
  }
}
