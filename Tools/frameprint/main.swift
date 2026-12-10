import Foundation
// 打印 402×874（iPhone 16）上的各区域矩形，供渲染脚本核对。
let f = NowPlayingLayout.frames(size: CGSize(width: 402, height: 874), safeAreaTop: 59)
func d(_ r: CGRect) -> String { "[\(r.minX),\(r.minY),\(r.width),\(r.height)]" }
print("{\"navBar\":\(d(f.navBar)),\"navContent\":\(d(f.navContent)),\"artworkArea\":\(d(f.artworkArea)),\"artwork\":\(d(f.artwork)),\"controlBand\":\(d(f.controlBand)),\"volumeArea\":\(d(f.volumeArea)),\"volumeSlider\":\(d(f.volumeSlider))}")
