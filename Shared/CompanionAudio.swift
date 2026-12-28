import SwiftUI
import AVFoundation
import Observation

@MainActor @Observable final class CompanionAudio:NSObject, AVAudioPlayerDelegate {
    var enabled=UserDefaults.standard.object(forKey:"journeyMusic") as? Bool ?? true {
        didSet { UserDefaults.standard.set(enabled,forKey:"journeyMusic") }
    }
    private(set) var currentTitle:String?
    private(set) var message=""
    @ObservationIgnored private var player:AVAudioPlayer?
    @ObservationIgnored private var bag:[URL]=[]
    @ObservationIgnored private var last:URL?
    @ObservationIgnored private var active=false
    @ObservationIgnored private var sessionID:UUID?
    let tracks:[URL]=((try? FileManager.default.contentsOfDirectory(at:Bundle.main.bundleURL.appendingPathComponent("Music"),includingPropertiesForKeys:nil)) ?? []).filter { ["wav","mp3","m4a"].contains($0.pathExtension.lowercased()) }
    private func choose() {
        if bag.isEmpty {
            bag=tracks.shuffled()
            if bag.count>1 && bag.last==last { bag.swapAt(0,bag.count-1) }
        }
        guard let url=bag.popLast() else { message="没有可用的本地音乐";return }
        last=url;currentTitle=url.deletingPathExtension().lastPathComponent
    }
    func update(phase:SessionPhase?) {
        active=phase == .active
        guard enabled && active else {player?.pause();return}
        if player?.isPlaying==true {return}
        if last==nil {choose()}
        for _ in tracks.indices {
            guard let url=last else {break}
            do {
                try AVAudioSession.sharedInstance().setCategory(.ambient,mode:.default,options:.mixWithOthers)
                if player==nil {
                    let sound=try AVAudioPlayer(contentsOf:url)
                    sound.delegate=self; sound.volume=0;player=sound
                }
                if let sound=player,sound.play() {
                    sound.setVolume(0.53,fadeDuration:0.55);message="";return
                }
            } catch {}
            player=nil;choose()
        }
        message="音乐暂时无法播放，计时仍在继续。"
    }
    nonisolated func audioPlayerDidFinishPlaying(_ sound:AVAudioPlayer,successfully flag:Bool) {
        let id=ObjectIdentifier(sound)
        Task { @MainActor [weak self] in
            guard let self,let p=self.player,ObjectIdentifier(p)==id else {return}
            self.player=nil;self.choose()
            if self.active {self.update(phase:.active)}
        }
    }
    func next(phase:SessionPhase?) {
        player?.stop();player=nil;choose();update(phase:phase)
    }
    func stop() { active=false;player?.pause() }
    func prepare(_ id:UUID?) {
        guard let id,sessionID != id else {return}
        sessionID=id;active=false;player?.stop();player=nil;choose()
    }
}

struct CompanionMusicControls: View {
    @Environment(CompanionAudio.self) private var audio
    @Environment(SessionStore.self) private var sessions
    var body: some View {
        @Bindable var audio=audio
        VStack(alignment:.leading,spacing:4) {
            HStack(spacing:12) {
                Image(systemName:audio.enabled ? "music.note.list":"speaker.slash").font(.title3)
                VStack(alignment:.leading,spacing:2) {
                    Text(audio.enabled ? audio.currentTitle ?? "舒缓音乐" : "安静计时").font(.subheadline.bold()).accessibilityIdentifier("trackName")
                    Text(audio.enabled ? "随机播放 · 共\(audio.tracks.count)首" : "音乐已关闭").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if audio.enabled && audio.tracks.count>1 {
                    Button {audio.next(phase:sessions.session?.phase)} label:{Image(systemName:"forward.end.fill").frame(width:42,height:44)}
                        .buttonStyle(.plain).accessibilityLabel("下一首").accessibilityIdentifier("nextTrack")
                }
                Toggle("舒缓音乐",isOn:$audio.enabled).labelsHidden().fixedSize().accessibilityIdentifier("musicSwitch")
                    .onChange(of:audio.enabled) { _,_ in audio.update(phase:sessions.session?.phase) }
            }
            if !audio.message.isEmpty {Text(audio.message).font(.footnote)}
        }.onAppear {audio.prepare(sessions.session?.id);audio.update(phase:sessions.session?.phase)}
    }
}
