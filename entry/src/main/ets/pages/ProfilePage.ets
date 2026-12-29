import { auth, UserStoreKey } from '../commons/components/Auth'
import { HcLoadingDialog } from '../commons/components/HcLoadingDialog'
import { HcNavBar } from '../commons/components/HcNavBar'
import { httpClient } from '../commons/utils/HttpClient'
import { User } from '../models'
import { promptAction } from '@kit.ArkUI'
import { photoAccessHelper } from '@kit.MediaLibraryKit'
import { fileIo } from '@kit.CoreFileKit'
import { FormData } from '@ohos/axios'
import { image } from '@kit.ImageKit'
import { logger } from '../commons/utils/Logger'

@Entry
@Component
struct ProfilePage {
  @StorageProp(UserStoreKey) user: User = {} as User
  dialog: CustomDialogController = new CustomDialogController({
    builder: HcLoadingDialog({ message: '更新中...' }),
    customStyle: true,
    alignment: DialogAlignment.Center
  })

  async updateNickName() {
    await httpClient.request<User, User>({
      url: 'userInfo/profile',
      method: 'post',
      data: {
        nickName: this.user.nickName
      } as User
    })
    promptAction.showToast({ message: '更新昵称成功' })
    auth.setUser(this.user)
  }

  async packAvatar(uri: string): Promise<ArrayBuffer> {
    const file: fileIo.File = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY)
    try {
      const source: image.ImageSource = image.createImageSource(file.fd)
      try {
        const packer: image.ImagePacker = image.createImagePacker()
        try {
          const options: image.PackingOption = { format: "image/jpeg", quality: 70 }
          return await packer.packing(source, options)
        } finally {
          await packer.release()
        }
      } finally {
        await source.release()
      }
    } finally {
      await fileIo.close(file)
    }
  }

  async updateAvatar() {
    // 1. 选择相册照片
    // 选择照片配置
    const photoSelectOptions = new photoAccessHelper.PhotoSelectOptions()
    photoSelectOptions.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE
    photoSelectOptions.maxSelectNumber = 1
    // 选择照片对象
    const photoPicker = new photoAccessHelper.PhotoViewPicker()
    const photoResult = await photoPicker.select(photoSelectOptions)
    const uri = photoResult.photoUris[0]
    if (!uri) {
      return
    }
    this.dialog.open()
    try {
      // 2. 压缩图片并写入应用沙箱
      const arrayBuffer: ArrayBuffer = await this.packAvatar(uri)
      const name: string = Date.now() + '.jpg'
      const path: string = getContext(this).cacheDir + '/' + name
      const file: fileIo.File = await fileIo.open(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE)
      try {
        const written: number = await fileIo.write(file.fd, arrayBuffer)
        if (written !== arrayBuffer.byteLength) {
          throw new Error('Incomplete avatar write')
        }
      } finally {
        await fileIo.close(file)
      }

      const formData: FormData = new FormData()
      formData.append('file', `internal://cache/${name}`)
      // 3. 提交数据
      await httpClient.request<string>({
        url: 'userInfo/avatar',
        method: 'post',
        data: formData,
        headers: { 'Content-Type': 'multipart/form-data' },
        context: getContext(this)
      })
      const user: User = await httpClient.request<User>({ url: 'userInfo' })
      this.user.avatar = user.avatar
      auth.setUser(this.user)
      promptAction.showToast({ message: '更新头像成功' })
    } catch (e) {
      logger.error('updateAvatar', JSON.stringify(e))
      promptAction.showToast({ message: '更新头像失败' })
    } finally {
      this.dialog.close()
    }
  }

  build() {
    Column() {
      HcNavBar({ title: '编辑资料', showRightIcon: false })
      List() {
        ListItem() {
          Row() {
            Text('头像')
            Image(this.user.avatar || $r('app.media.ic_mine_avatar'))
              .alt($r('app.media.ic_mine_avatar'))
              .width(40)
              .aspectRatio(1)
              .borderRadius(20)
              .border({ width: 0.5, color: $r('app.color.common_gray_border') })
              .onClick(() => {
                this.updateAvatar()
              })
          }
          .width('100%')
          .height(60)
          .justifyContent(FlexAlign.SpaceBetween)
        }

        ListItem() {
          Row() {
            Text('昵称')
            TextInput({ text: this.user.nickName })
              .fontColor($r('app.color.common_gray_03'))
              .textAlign(TextAlign.End)
              .layoutWeight(1)
              .padding(0)
              .height(60)
              .backgroundColor($r('app.color.white'))
              .borderRadius(0)
              .onChange((value) => this.user.nickName = value)
              .onSubmit(() => {
                this.updateNickName()
              })
          }
          .width('100%')
          .justifyContent(FlexAlign.SpaceBetween)
        }
      }
      .width('100%')
      .height('100%')
      .padding({
        left: 35,
        right: 35,
        top: 15,
        bottom: 15
      })
      .divider({ strokeWidth: 0.5, color: $r('app.color.common_gray_bg') })
    }
  }
}