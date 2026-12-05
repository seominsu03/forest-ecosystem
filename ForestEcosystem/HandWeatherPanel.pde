class HandWeatherPanel {
  final HandWeatherController control;
  final float x=10,y=10,w=714,h=575;
  HandCameraWindow window;
  final java.util.concurrent.ConcurrentLinkedQueue<Integer> actions = new java.util.concurrent.ConcurrentLinkedQueue<Integer>();
  int pressedButton=-1;
  boolean captured;
  float pressX,pressY;

  HandWeatherPanel(HandWeatherController control){this.control=control;control.parent.registerMethod("dispose",this);}
  boolean box(float px,float py,float bx,float by,float bw,float bh){return px>=bx&&px<bx+bw&&py>=by&&py<by+bh;}
  int buttonAt(float px,float py){
    if(!control.windowOpen)return -1;
    if(box(px,py,x+w-60,y+12,46,27))return 0;
    if(box(px,py,x+18,y+449,200,36))return 1;
    if(box(px,py,x+230,y+449,140,36))return 2;
    if(box(px,py,x+382,y+449,158,36))return 3;
    if(box(px,py,x+552,y+449,144,36))return 4;
    return -1;
  }
  boolean press(float px,float py){
    if(!control.windowOpen)return false;
    captured=true;pressedButton=buttonAt(px,py);pressX=px;pressY=py;return true;
  }
  boolean release(float px,float py){
    if(!captured)return false;
    captured=false;int id=pressedButton;pressedButton=-1;
    if(id<0||id!=buttonAt(px,py)||dist(px,py,pressX,pressY)>=5)return true;
    actions.add(id);
    return true;
  }
  void openWindow(){
    if(window==null){
      window=new HandCameraWindow(this);
      PApplet.runSketch(new String[]{"HandCameraWindow"},window);
    } else if(window.getSurface()!=null){window.getSurface().setVisible(true);window.loop();}
    synchronized(control){ if(!control.windowOpen)control.openCamera(); }
  }
  void updateWindow(){
    Integer id;
    while((id=actions.poll())!=null){
      synchronized(control){
        if(id==0)close();
        else if(id==1)control.beginMeasurement();
        else if(id==2)control.cancelMeasurement();
        else if(id==3)control.nextCamera();
        else if(id==4 && !control.measuring())control.openCamera();
      }
    }
  }
  void close(){
    synchronized(control){control.closeCamera();captured=false;pressedButton=-1;}
    if(window!=null && window.getSurface()!=null){window.getSurface().setVisible(false);window.noLoop();}
  }
  public void dispose(){
    close();
    if(window!=null && window.getSurface()!=null){window.getSurface().stopThread();window.dispose();}
  }
  void button(PGraphics g,float bx,float by,float bw,String label,boolean enabled){
    g.noStroke();g.fill(enabled?color(54,91,64):color(204,213,198));g.rect(bx,by,bw,36,4);
    g.fill(enabled?color(255):color(109,122,105));g.textAlign(CENTER,CENTER);g.textSize(12);g.text(label,bx+bw/2,by+18);
  }
  void draw(PGraphics g){
    if(!control.windowOpen)return;
    g.pushStyle();g.noStroke();
    g.fill(247,248,237);g.rect(x,y,w,h,7);g.fill(37,66,46);g.textAlign(LEFT,TOP);g.textSize(18);
    g.text("손 인식 · 날씨와 손하트",x+18,y+16);g.textSize(12);g.text("닫기",x+w-51,y+18);
    g.fill(27,35,31);g.rect(x+18,y+58,440,330);
    if(control.preview!=null){
      g.pushMatrix();g.translate(x+458,y+58);g.scale(-1,1);g.imageMode(CORNER);g.noTint();g.image(control.preview,0,0,440,330);g.popMatrix();
      if(!control.detectedHands.isEmpty()){
        g.pushMatrix();g.translate(x+458,y+58);g.scale(-440.0/control.preview.width,330.0/control.preview.height);
        g.stroke(control.heartNow?color(255,115,180):control.gesture==1?color(70,240,130):control.gesture==-1?color(255,100,100):color(255,210,80));g.strokeWeight(2);
        for(PVector[] hand:control.detectedHands){
        g.stroke(control.heartNow?color(255,115,180):color(255,210,80));
        for(int[] chain:control.BONES)for(int i=1;i<chain.length;i++)g.line(hand[chain[i-1]].x,hand[chain[i-1]].y,hand[chain[i]].x,hand[chain[i]].y);
        g.noStroke();g.fill(255);for(PVector point:hand)g.ellipse(point.x,point.y,6,6);}
        g.popMatrix();
      }
    }
    g.fill(37,66,46);g.textAlign(LEFT,TOP);g.textSize(13);
    g.text("엄지 위: 맑음\n엄지 아래: 비\n양손 큰 하트: 하트 효과\n그 외: 현재 날씨 유지",x+476,y+62,220,90);
    g.textSize(12);g.text("손목까지 손을 보여 주세요.\n측정은 실제 시간 5초입니다.",x+476,y+152,220,55);
    g.text("위 "+control.upVotes+" / 아래 "+control.downVotes+"\n무시 "+control.ignored,x+476,y+219);
    g.textSize(11);g.text(control.heartDiagnostics(),x+476,y+270,220,117);
    g.textSize(10);String camera=control.cameras.length>0?control.cameras[control.cameraIndex]:"카메라 없음";
    g.text("카메라 "+(control.cameraIndex+1)+": "+camera,x+18,y+393,w-36,22);
    g.fill(217,226,208);g.rect(x+18,y+422,w-36,8,3);g.fill(72,143,98);g.rect(x+18,y+422,(w-36)*control.progress(),8,3);
    button(g,x+18,y+449,200,control.measuring()?"측정 중 · "+nf(5-control.progress()*5,1,1)+"초":"5초 손 인식",control.ready());
    button(g,x+230,y+449,140,"측정 취소",control.measuring());
    button(g,x+382,y+449,158,"다음 카메라",!control.measuring()&&control.cameras.length>1);
    button(g,x+552,y+449,144,"다시 연결",!control.measuring());
    g.textAlign(LEFT,TOP);g.fill(37,66,46);g.textSize(12);g.text(control.message,x+18,y+497,w-36,26);g.text(control.result,x+18,y+525,w-36,25);
    g.popStyle();
  }
}

// JAVA2D companion window. Webcam/model updates and weather mutations stay on
// the main sketch thread; this window only draws and queues user requests.
class HandCameraWindow extends PApplet {
  final HandWeatherPanel panel;
  HandCameraWindow(HandWeatherPanel panel){this.panel=panel;}
  public void settings(){size(734,595,JAVA2D);}
  public void setup(){
    surface.setTitle("손 인식 · 날씨 조작");
    surface.setResizable(false);
    textFont(createFont("Malgun Gothic",16));
    frameRate(30);
    // Position alongside the project when space permits; the user can move it.
    int px=min(max(0,displayWidth-width),1220);
    surface.setLocation(px,80);
  }
  public void draw(){
    background(232,237,228);
    synchronized(panel.control){panel.draw(g);}
  }
  public void mousePressed(){synchronized(panel.control){panel.press(mouseX,mouseY);}}
  public void mouseReleased(){synchronized(panel.control){panel.release(mouseX,mouseY);}}
  public void keyPressed(){
    if(key==ESC){key=0;exit();}
    else if(key==' ')panel.actions.add(1);
  }
  // Never call PApplet.exit(): closing the camera must not exit the project JVM.
  @Override public void exit(){
    panel.actions.add(0);
    if(surface!=null)surface.setVisible(false);
    noLoop();
  }
}
