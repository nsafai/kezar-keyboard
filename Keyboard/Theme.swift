import UIKit

struct Theme: Equatable {
    let dark: Bool

    var key: UIColor { dark ? UIColor(white: 0.42, alpha: 1) : .white }
    var functionKey: UIColor {
        dark ? UIColor(white: 0.26, alpha: 1) : UIColor(red: 0.67, green: 0.69, blue: 0.73, alpha: 1)
    }
    var text: UIColor { dark ? .white : .black }
    var secondaryText: UIColor { dark ? UIColor(white: 0.72, alpha: 1) : UIColor(white: 0.36, alpha: 1) }
    var keyShadow: UIColor { dark ? UIColor(white: 0, alpha: 0.55) : UIColor(white: 0, alpha: 0.32) }
    var pill: UIColor { dark ? UIColor(white: 1, alpha: 0.16) : UIColor(white: 0, alpha: 0.08) }
    var divider: UIColor { dark ? UIColor(white: 1, alpha: 0.14) : UIColor(white: 0, alpha: 0.14) }
    var misspelled: UIColor { .systemRed }
    var selection: UIColor { .systemBlue }

    func keyColor(function: Bool, pressed: Bool) -> UIColor {
        (function != pressed) ? functionKey : key
    }
}
