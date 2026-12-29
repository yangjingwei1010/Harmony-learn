import { logger } from '../../commons/utils/Logger'
import { media } from '@kit.MediaKit'
import { fileIo } from '@kit.CoreFileKit'
import { InterviewAudioItem } from '../../commons/utils/AudioDB'

@Component
export struct AudioPlayer {
  @State
  playing: boolean = false
  @Prop item: InterviewAudioItem = {} as InterviewAudioItem
  avPlayer?: media.AVPlayer
  file?: fileIo.File
  starting: boolean = false
  cancelled: boolean = false
  @State total: number = 0
  @State value: number = 0

  async startPlay(): Promise<void> {
    if (this.starting || this.avPlayer) {
      return
    }
    this.starting = true
    this.cancelled = false
    let file: fileIo.File | undefined = undefined
    let player: media.AVPlayer | undefined = undefined
    try {
      file = await fileIo.open(this.item.path, fileIo.OpenMode.READ_ONLY)
      if (this.cancelled) {
        return
      }
      const avPlayer: media.AVPlayer = await media.createAVPlayer()
      player = avPlayer
      if (this.cancelled) {
        return
      }
      avPlayer.on('stateChange', state => {
        if (this.avPlayer !== avPlayer) {
          return
        }
        if (state === 'initialized') {
          avPlayer.prepare()
        } else if (state === 'prepared') {
          avPlayer.loop = true
          this.total = avPlayer.duration
          avPlayer.play()
        }
      })
      // 当前播放时间改变
      avPlayer.on('timeUpdate', (time) => {
        if (this.avPlayer === avPlayer) {
          this.value = time
        }
      })
      avPlayer.url = `fd://${file.fd}`
      this.avPlayer = avPlayer
      this.file = file
      this.playing = true
    } catch (e) {
      logger.error('startPlay', JSON.stringify(e))
    } finally {
      this.starting = false
      if (!this.avPlayer) {
        await this.releasePlayer(player, file)
      }
    }
  }

  async releasePlayer(player?: media.AVPlayer, file?: fileIo.File): Promise<void> {
    try {
      try {
        if (player) {
          await player.release()
        }
      } finally {
        if (file) {
          await fileIo.close(file)
        }
      }
    } catch (e) {
      logger.error('releasePlayer', JSON.stringify(e))
    }
  }

  stopPlay(): void {
    this.cancelled = true
    const player: media.AVPlayer | undefined = this.avPlayer
    const file: fileIo.File | undefined = this.file
    this.avPlayer = undefined
    this.file = undefined
    this.playing = false
    this.releasePlayer(player, file)
  }

  build() {
    Column({ space: 20 }) {
      Image($r('app.media.ic_mine_audio'))
        .width(100)
        .aspectRatio(1)
      Text(this.item.name)
        .fontSize(18)

      Row({ space: 20 }) {
        Image(!this.playing ? $r('sys.media.ohos_ic_public_play') : $r('sys.media.ohos_ic_public_pause'))
          .width(24)
          .aspectRatio(1)
          .onClick(() => {
            if (!this.playing) {
              this.startPlay()
            } else {
              this.stopPlay()
            }
          })
        Progress({ value: this.value, total: this.total })
          .layoutWeight(1)
          .margin({ top: 20, bottom: 20 })
      }
      .width('80%')
    }
    .justifyContent(FlexAlign.Center)
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.white'))
    .onDisAppear(() => {
      this.stopPlay()
    })
  }
}