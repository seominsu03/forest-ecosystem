import java.io.File;
import java.io.IOException;
import java.util.EnumSet;
import javax.sound.sampled.AudioInputStream;
import javax.sound.sampled.AudioSystem;
import javax.sound.sampled.Clip;
import javax.sound.sampled.LineUnavailableException;
import javax.sound.sampled.UnsupportedAudioFileException;

class AnimalSelectionAudio {
  private final EnumMap<Species, Clip> clips = new EnumMap<Species, Clip>(Species.class);
  private final EnumSet<Species> unavailable = EnumSet.noneOf(Species.class);
  private final PApplet parent;
  private Clip playing;

  AnimalSelectionAudio(PApplet parent) {
    this.parent = parent;
    parent.registerMethod("dispose", this);
  }

  synchronized void play(Species species) {
    Clip clip = clips.get(species);
    if (clip == null && !unavailable.contains(species)) clip = load(species);
    stop();
    playing = clip;
    if (playing == null) return;
    playing.setFramePosition(0);
    playing.start();
  }

  synchronized void stop() {
    if (playing != null) {
      playing.stop();
      playing = null;
    }
  }

  private Clip load(Species species) {
    String fileName = species.name().toLowerCase(java.util.Locale.ROOT) + ".wav";
    Clip clip = null;
    try (AudioInputStream audio = AudioSystem.getAudioInputStream(new File(parent.dataPath("audio/" + fileName)))) {
      clip = AudioSystem.getClip();
      clip.open(audio);
      clips.put(species, clip);
      return clip;
    } catch (IOException | UnsupportedAudioFileException | LineUnavailableException | IllegalArgumentException error) {
      if (clip != null) clip.close();
      unavailable.add(species);
      System.err.println("동물 소리 재생 불가: " + fileName + " (" + error.getMessage() + ")");
      return null;
    }
  }

  public synchronized void dispose() {
    stop();
    for (Clip clip : clips.values()) clip.close();
    clips.clear();
  }
}
