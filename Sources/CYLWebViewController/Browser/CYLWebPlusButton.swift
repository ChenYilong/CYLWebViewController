import CYLTabBarController
import UIKit

/// [EN] The plus button of the browser's flat tab bar: larger than the items, on their centre line, with its own tap (a new page) and no
///      plus child view controller. Its context contains `CYLWeb`, apart from other projects' CYLTabBar.
/// [CN] 浏览器扁平 TabBar 的 PlusButton：比其他按钮大、中心线与其他按钮对齐，自带点击事件（打开新页面），没有 PlusChildViewController。
///      其 context 含 `CYLWeb`，与其他项目的 CYLTabBar 区分。
@objc(CYLWebPlusButton)
open class CYLWebPlusButton: CYLPlusButton, CYLPlusButtonSubclassing {

    // [EN] The circle is about 1.75 times an item's icon (about 17 pt); the touch area keeps Apple's 44 pt minimum.
    // [CN] 圆形图标约为其他按钮图标（约 17 pt）的 1.75 倍；点击区域保持 44 pt。
    static let diameter: CGFloat = 30
    static let touchSide: CGFloat = 44

    // [EN] `required`: `plusButton()` makes an instance of the subclass it is called on.
    // [CN] `required`：`plusButton()` 按调用它的子类创建实例。
    public required override init(frame: CGRect) { super.init(frame: frame) }

    public required init?(coder: NSCoder) { super.init(coder: coder) }

    public class func plusButton() -> Any {
        let configuration = UIImage.SymbolConfiguration(pointSize: diameter)
        let image = UIImage(systemName: "plus.circle.fill", withConfiguration: configuration)?
            .withTintColor(.systemBlue, renderingMode: .alwaysOriginal) ?? UIImage()
        let button = self.init(frame: CGRect(x: 0, y: 0, width: touchSide, height: touchSide))
        button.setImage(image, for: .normal)
        button.addTarget(button, action: #selector(tapped), for: .touchUpInside)
        return button
    }

    public class func tabBarContext() -> String { "CYLWeb.browser" }

    // [EN] After back and forward. [CN] 位于后退、前进之后。
    public class func indexOfPlusButtonInTabBar() -> UInt { 2 }

    public class func alignsTitleWithTabBarItemTitles() -> Bool { false }

    // [EN] On the centre line of the other items' icons, which sit above the middle of the 49 pt row.
    // [CN] 与其他按钮图标的水平中心线对齐（图标位于 49 pt 行中线偏上）。
    public override func constantOfPlusButtonCenterYOffset(forTabBarHeight tabBarHeight: CGFloat) -> CGFloat { -7 }

    // [EN] One button serves every browser of its context: the tap goes to the browser that holds it now.
    // [CN] 同一 context 的所有浏览器共用一个按钮：点击交给当前持有它的浏览器。
    @objc private func tapped() {
        var responder: UIResponder? = next
        while let current = responder {
            if let browser = current as? CYLWebBrowserViewController {
                browser.plusButtonTapped()
                return
            }
            responder = current.next
        }
    }
}

/// [EN] The same button for the search bar style, where back and forward are in the address field: it comes first.
/// [CN] 搜索栏样式用的同一按钮：后退、前进在地址栏中，所以它排在第一个。
@objc(CYLWebSearchBarPlusButton)
final class CYLWebSearchBarPlusButton: CYLWebPlusButton {
    override class func tabBarContext() -> String { "CYLWeb.browser.searchBar" }
    override class func indexOfPlusButtonInTabBar() -> UInt { 0 }
}
