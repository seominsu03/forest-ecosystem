// B: temporary observation only; ecological effects have already been calculated.
class EventFocus {
  final ArrayList<SimulationNotice> pending=new ArrayList<SimulationNotice>();
  SimulationNotice active;
  long run=-1,generation=-1,cursor=-1,started;
  boolean resumeAfter,preview,first,caveOpen,forestOpen;
  long follow;
  String area;
  float x,z,distance,yaw,pitch;
  boolean isActive(){return active!=null;}
  void update(ViewDataSource source,SimulationView view) {
    SimulationSnapshot snapshot=source.snapshot();
    long gen=source instanceof SimulationNoticeDataSource?((SimulationNoticeDataSource)source).noticeGeneration():0;
    if(run!=snapshot.runId || generation!=gen) {
      if(active!=null)restore(view);
      active=null;pending.clear();run=snapshot.runId;generation=gen;cursor=-1;
    }
    if(source instanceof SimulationNoticeDataSource)
      for(SimulationNotice notice:((SimulationNoticeDataSource)source).simulationNoticesAfter(cursor)) {
        if(notice.runId!=run || notice.id<=cursor || notice.step>snapshot.step)continue;
        cursor=notice.id;
        if(notice.type==NoticeType.LIGHTNING || notice.type==NoticeType.DISASTER_STARTED)pending.add(notice);
      }
    if(active!=null && System.nanoTime()-started>=5000000000L) {
      if(!pending.isEmpty()){showNext(view);return;}
      restore(view);active=null;
      if(resumeAfter && source.snapshot().state==SimulationState.PAUSED)
        source.submit(new SimulationRequest(CommandType.RESUME));
    }
    if(active==null && !pending.isEmpty()) {
      WorldView3D world=view.world3D;ObserverCamera3D camera=world.camera;
      resumeAfter=snapshot.state==SimulationState.RUNNING;
      preview=world.rabbitPreview;follow=world.followId;first=world.firstPerson;area=world.area;
      x=camera.centerX;z=camera.centerZ;distance=camera.distance;yaw=camera.yaw;pitch=camera.pitch;
      caveOpen=view.cave.open;forestOpen=view.forestInterior.open;
      if(resumeAfter)source.submit(new SimulationRequest(CommandType.PAUSE));
      view.weatherPanel.close();view.pressed=false;view.orbiting=false;view.dragged=false;
      view.controls.pressedButton=-1;view.pressedTab=-1;
      showNext(view);
    }
  }
  void showNext(SimulationView view) {
    active=pending.remove(0);started=System.nanoTime();
    WorldView3D world=view.world3D;ObserverCamera3D camera=world.camera;
    world.observation=active;world.rabbitPreview=false;world.followId=-1;world.area="map";
    view.cave.open=false;view.forestInterior.open=false;camera.trackingReady=false;
    boolean drought=active.type==NoticeType.DISASTER_STARTED && active.disaster.type==DisasterType.DROUGHT;
    camera.centerX=drought?100:active.type==NoticeType.LIGHTNING?active.lightning.x:active.disaster.centerX;
    camera.centerZ=drought?75:active.type==NoticeType.LIGHTNING?active.lightning.y:active.disaster.centerY;
    camera.distance=drought?245:active.type==NoticeType.LIGHTNING?35:max(40,active.disaster.radius*5);
    if(!drought && world.inForest(camera.centerX,camera.centerZ)) {
      world.area="forest";
      camera.centerX=map(camera.centerX,135,199,0,100);
      camera.centerZ=map(camera.centerZ,80,145,0,60);
      camera.distance*=1.56f;
    }
    camera.yaw=-0.35f;camera.pitch=1.05f;
  }
  void restore(SimulationView view) {
    WorldView3D world=view.world3D;ObserverCamera3D camera=world.camera;
    world.observation=null;world.rabbitPreview=preview;world.followId=follow;world.firstPerson=first;world.area=area;
    camera.centerX=x;camera.centerZ=z;camera.distance=distance;camera.yaw=yaw;camera.pitch=pitch;camera.trackingReady=false;
    view.cave.open=caveOpen;view.forestInterior.open=forestOpen;
  }
  void draw(EventTimeline timeline) {
    if(active==null)return;
    String label=active.type==NoticeType.LIGHTNING?"낙뢰 발생":active.disaster.type==DisasterType.WILDFIRE?"산불 발생":"가뭄 발생";
    int remaining=max(1,(int)Math.ceil(5-(System.nanoTime()-started)/1000000000.0));
    pushStyle();noStroke();fill(32,49,57,235);rect(20,654,720,72,5);
    fill(245,242,220);textAlign(LEFT,TOP);textSize(15);
    text(label+" · 휠 확대/축소 · "+remaining+"초 후 복귀",32,664);
    textSize(12);text(timeline.extinctionTime(active.step),32,694);popStyle();
  }
}
