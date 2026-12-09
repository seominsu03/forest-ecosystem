import processing.serial.Serial;

// Only controls orbit in the selected animal's third-person view.
// Arduino sends J,x,y\n at115200; the joystick switch is intentionally unused.
class JoystickCamera {
  final PApplet parent;
  String portName="";
  String[] ports=new String[0];
  java.util.prefs.Preferences preferences;
  boolean autoConnect;
  final int baudRate=115200;
  // User's observed neutral values. Dead zone suppresses resting noise.
  final int centerX=524,centerY=492,deadZone=60;
  final boolean invertX=false,invertY=false;
  final float mousePixelsPerSecond=140;
  final StringBuilder line=new StringBuilder();
  Serial connection;
  boolean discardLine;
  int rawX=centerX,rawY=centerY;
  long receivedAt,updatedAt=System.nanoTime();
  String connectionMessage="조이스틱 미연결 · F9 재연결";

  JoystickCamera(PApplet parent) {
    this.parent=parent;parent.registerMethod("dispose",this);
    try {
      preferences=java.util.prefs.Preferences.userRoot().node("forest-ecosystem/joystick-camera");
      portName=preferences.get("port","");autoConnect=preferences.getBoolean("autoConnect",false);
    }catch(RuntimeException error){println("조이스틱 설정 읽기 실패: "+error.getMessage());}
    refreshPorts();
  }

  void refreshPorts() {
    try {ports=Serial.list();}
    catch(RuntimeException | LinkageError error){ports=new String[0];connectionMessage="포트 검색 실패";}
  }
  void nextPort() {
    if(connection!=null || ports.length==0)return;
    int selected=-1;
    for(int i=0;i<ports.length;i++)if(ports[i].equals(portName))selected=i;
    portName=ports[(selected+1)%ports.length];
  }
  void remember(boolean automatic) {
    autoConnect=automatic;
    if(preferences==null)return;
    try {preferences.put("port",portName);preferences.putBoolean("autoConnect",automatic);preferences.flush();}
    catch(Exception error){println("조이스틱 설정 저장 실패: "+error.getMessage());}
  }
  void disconnect(){stop();remember(false);connectionMessage="조이스틱 연결 해제";}
  void connect() {
    stop();
    try {
      boolean found=false;
      refreshPorts();
      for(String candidate:ports)if(portName.equalsIgnoreCase(candidate)){found=true;break;}
      if(!found){connectionMessage="설정에서 포트를 선택해 주세요";println(connectionMessage);return;}
      connection=new Serial(parent,portName,baudRate);
      connection.clear();receivedAt=0;updatedAt=System.nanoTime();
      connectionMessage=portName+" 연결 · 데이터 대기";remember(true);
      println("조이스틱 "+portName+" /115200 연결. Arduino 시리얼 모니터는 닫아 주세요.");
    }catch(RuntimeException | LinkageError error){
      stop();connectionMessage=portName+" 연결 실패 · 모니터 닫고 F9";
      println(connectionMessage+" ("+error.getMessage()+")");
    }
  }

  void update(WorldView3D world,boolean menuOpen) {
    long now=System.nanoTime();
    float dt=constrain((float)((now-updatedAt)/1000000000.0),0,0.1f);updatedAt=now;
    if(connection==null)return;
    try {
      // Drain startup noise and use only the latest complete valid packet.
      for(int budget=0;budget<2048 && connection.available()>0;budget++) {
        int value=connection.read();if(value<0)break;
        if(value=='\r')continue;
        if(value=='\n') {
          if(!discardLine)accept(line.toString());
          line.setLength(0);discardLine=false;
        }else if(!discardLine) {
          if(value<32 || value>126 || line.length()>=32){line.setLength(0);discardLine=true;}
          else line.append((char)value);
        }
      }
    }catch(RuntimeException | LinkageError error){
      stop();connectionMessage="조이스틱 연결 끊김 · F9 재연결";println(connectionMessage);return;
    }
    if(!fresh() || menuOpen || world==null || world.rabbitPreview || world.followId<0 || world.firstPerson)return;
    float x=axis(rawX,centerX),y=axis(rawY,centerY);
    if(invertX)x=-x;if(invertY)y=-y;
    // Same camera method as right-drag, integrated by frame time, not packet count.
    if(x!=0 || y!=0)world.camera.orbitFollow(x*mousePixelsPerSecond*dt,y*mousePixelsPerSecond*dt);
  }

  void accept(String packet) {
    String[] parts=packet.trim().split(",",-1);
    if(parts.length!=3 || !parts[0].equals("J"))return;
    try {
      int x=Integer.parseInt(parts[1].trim()),y=Integer.parseInt(parts[2].trim());
      if(x<0 || x>1023 || y<0 || y>1023)return;
      rawX=x;rawY=y;receivedAt=System.nanoTime();
    }catch(NumberFormatException error){ /* Ignore incomplete/garbled input. */ }
  }
  float axis(int value,int center) {
    int delta=value-center;
    if(abs(delta)<=deadZone)return 0;
    float reach=delta>0?1023-center-deadZone:center-deadZone;
    return Math.signum(delta)*constrain((abs(delta)-deadZone)/max(1,reach),0,1);
  }
  boolean fresh(){return receivedAt!=0 && System.nanoTime()-receivedAt<=500000000L;}
  String statusText(){
    if(connection==null)return connectionMessage;
    if(!fresh())return portName+" 데이터 대기 · F9 재연결";
    return "조이스틱 "+portName+" · X "+rawX+" / Y "+rawY;
  }
  void stop(){
    Serial old=connection;connection=null;receivedAt=0;line.setLength(0);discardLine=false;
    if(old!=null)try{old.stop();}catch(RuntimeException error){println(error.getMessage());}
  }
  public void dispose(){stop();}
}
