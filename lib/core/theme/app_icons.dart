import 'package:flutter/widgets.dart';

/// The app's one icon set: Lucide (ISC licence, assets/fonts/Lucide-LICENSE.txt)
/// at its 300 weight (1.55 px stroke), bundled as the `Lucide` font family.
/// Release builds tree-shake the font down to the glyphs listed here.
///
/// Use these instead of Material `Icons`: one stroke width and one visual
/// language across every screen. To add one, find its name on lucide.dev
/// and its codepoint in the font's codepoints.json.
abstract final class AppIcons {
  /// lucide: activity
  static const activity = IconData(0xe038, fontFamily: 'Lucide');
  /// lucide: plus
  static const add = IconData(0xe13d, fontFamily: 'Lucide');
  /// lucide: credit-card
  static const addCard = IconData(0xe0aa, fontFamily: 'Lucide');
  /// lucide: shield-check
  static const admin = IconData(0xe1ff, fontFamily: 'Lucide');
  /// lucide: shirt
  static const apparel = IconData(0xe1ca, fontFamily: 'Lucide');
  /// lucide: clipboard-check
  static const approvals = IconData(0xe219, fontFamily: 'Lucide');
  /// lucide: arrow-down-right
  static const arrowDownRight = IconData(0xe045, fontFamily: 'Lucide');
  /// lucide: arrow-right
  static const arrowRight = IconData(0xe049, fontFamily: 'Lucide');
  /// lucide: arrow-up-right
  static const arrowUpRight = IconData(0xe04d, fontFamily: 'Lucide');
  /// lucide: award
  static const award = IconData(0xe04f, fontFamily: 'Lucide');
  /// lucide: shopping-bag
  static const bag = IconData(0xe15b, fontFamily: 'Lucide');
  /// lucide: scale
  static const balance = IconData(0xe212, fontFamily: 'Lucide');
  /// lucide: landmark
  static const bank = IconData(0xe23a, fontFamily: 'Lucide');
  /// lucide: banknote-arrow-down
  static const banknoteIn = IconData(0xe64c, fontFamily: 'Lucide');
  /// lucide: banknote-arrow-up
  static const banknoteOut = IconData(0xe64d, fontFamily: 'Lucide');
  /// lucide: chart-column
  static const barChart = IconData(0xe2a3, fontFamily: 'Lucide');
  /// lucide: bell
  static const bell = IconData(0xe059, fontFamily: 'Lucide');
  /// lucide: bell-ring
  static const bellRing = IconData(0xe224, fontFamily: 'Lucide');
  /// lucide: building-2
  static const building = IconData(0xe290, fontFamily: 'Lucide');
  /// lucide: building
  static const business = IconData(0xe1cc, fontFamily: 'Lucide');
  /// lucide: cake
  static const cake = IconData(0xe344, fontFamily: 'Lucide');
  /// lucide: calendar
  static const calendar = IconData(0xe063, fontFamily: 'Lucide');
  /// lucide: calendar-clock
  static const calendarEdit = IconData(0xe304, fontFamily: 'Lucide');
  /// lucide: calendar-fold
  static const calendarGrid = IconData(0xe5b4, fontFamily: 'Lucide');
  /// lucide: calendar-days
  static const calendarMonth = IconData(0xe2b9, fontFamily: 'Lucide');
  /// lucide: camera
  static const camera = IconData(0xe064, fontFamily: 'Lucide');
  /// lucide: switch-camera
  static const cameraSwitch = IconData(0xe17c, fontFamily: 'Lucide');
  /// lucide: megaphone
  static const campaign = IconData(0xe235, fontFamily: 'Lucide');
  /// lucide: shopping-cart
  static const cart = IconData(0xe15c, fontFamily: 'Lucide');
  /// lucide: shapes
  static const category = IconData(0xe4b3, fontFamily: 'Lucide');
  /// lucide: chart-pie
  static const chartPie = IconData(0xe06b, fontFamily: 'Lucide');
  /// lucide: message-circle
  static const chat = IconData(0xe116, fontFamily: 'Lucide');
  /// lucide: check
  static const check = IconData(0xe06c, fontFamily: 'Lucide');
  /// lucide: check-check
  static const checkAll = IconData(0xe38e, fontFamily: 'Lucide');
  /// lucide: circle-check
  static const checkCircle = IconData(0xe226, fontFamily: 'Lucide');
  /// lucide: list-todo
  static const checklist = IconData(0xe4c3, fontFamily: 'Lucide');
  /// lucide: chevron-down
  static const chevronDown = IconData(0xe06d, fontFamily: 'Lucide');
  /// lucide: chevron-left
  static const chevronLeft = IconData(0xe06e, fontFamily: 'Lucide');
  /// lucide: chevron-right
  static const chevronRight = IconData(0xe06f, fontFamily: 'Lucide');
  /// lucide: circle-arrow-right
  static const circleArrowRight = IconData(0xe07a, fontFamily: 'Lucide');
  /// lucide: clipboard-list
  static const clipboardList = IconData(0xe086, fontFamily: 'Lucide');
  /// lucide: clock
  static const clock = IconData(0xe087, fontFamily: 'Lucide');
  /// lucide: x
  static const close = IconData(0xe1b2, fontFamily: 'Lucide');
  /// lucide: cloud-sun
  static const cloudSun = IconData(0xe216, fontFamily: 'Lucide');
  /// lucide: coins
  static const coins = IconData(0xe097, fontFamily: 'Lucide');
  /// lucide: construction
  static const construction = IconData(0xe3b4, fontFamily: 'Lucide');
  /// lucide: contact
  static const contacts = IconData(0xe09c, fontFamily: 'Lucide');
  /// lucide: copy
  static const copy = IconData(0xe09e, fontFamily: 'Lucide');
  /// lucide: corner-up-left
  static const cornerUpLeft = IconData(0xe0a7, fontFamily: 'Lucide');
  /// lucide: building-2
  static const corporate = IconData(0xe290, fontFamily: 'Lucide');
  /// lucide: layout-dashboard
  static const dashboard = IconData(0xe1c1, fontFamily: 'Lucide');
  /// lucide: calendar-range
  static const dateRange = IconData(0xe2bd, fontFamily: 'Lucide');
  /// lucide: trash-2
  static const delete = IconData(0xe18e, fontFamily: 'Lucide');
  /// lucide: monitor-smartphone
  static const devices = IconData(0xe3a2, fontFamily: 'Lucide');
  /// lucide: file-text
  static const document = IconData(0xe0cc, fontFamily: 'Lucide');
  /// lucide: circle-check-big
  static const done = IconData(0xe07c, fontFamily: 'Lucide');
  /// lucide: download
  static const download = IconData(0xe0b2, fontFamily: 'Lucide');
  /// lucide: pencil
  static const edit = IconData(0xe1f9, fontFamily: 'Lucide');
  /// lucide: at-sign
  static const email = IconData(0xe04e, fontFamily: 'Lucide');
  /// lucide: id-card
  static const employee = IconData(0xe617, fontFamily: 'Lucide');
  /// lucide: corner-down-left
  static const enter = IconData(0xe0a1, fontFamily: 'Lucide');
  /// lucide: circle-alert
  static const error = IconData(0xe077, fontFamily: 'Lucide');
  /// lucide: calendar
  static const event = IconData(0xe063, fontFamily: 'Lucide');
  /// lucide: calendar-check-2
  static const eventAvailable = IconData(0xe2b8, fontFamily: 'Lucide');
  /// lucide: calendar-range
  static const eventNote = IconData(0xe2bd, fontFamily: 'Lucide');
  /// lucide: puzzle
  static const extension = IconData(0xe29c, fontFamily: 'Lucide');
  /// lucide: eye
  static const eye = IconData(0xe0ba, fontFamily: 'Lucide');
  /// lucide: eye-off
  static const eyeOff = IconData(0xe0bb, fontFamily: 'Lucide');
  /// lucide: factory
  static const factory = IconData(0xe29f, fontFamily: 'Lucide');
  /// lucide: list-filter
  static const filter = IconData(0xe460, fontFamily: 'Lucide');
  /// lucide: flashlight
  static const flashlight = IconData(0xe0d3, fontFamily: 'Lucide');
  /// lucide: folders
  static const folders = IconData(0xe33f, fontFamily: 'Lucide');
  /// lucide: messages-square
  static const forum = IconData(0xe40d, fontFamily: 'Lucide');
  /// lucide: images
  static const gallery = IconData(0xe5c4, fontFamily: 'Lucide');
  /// lucide: gauge
  static const gauge = IconData(0xe1bf, fontFamily: 'Lucide');
  /// lucide: chart-no-axes-column-increasing
  static const grades = IconData(0xe06a, fontFamily: 'Lucide');
  /// lucide: layout-grid
  static const grid = IconData(0xe0ff, fontFamily: 'Lucide');
  /// lucide: network
  static const groups = IconData(0xe125, fontFamily: 'Lucide');
  /// lucide: handshake
  static const handshake = IconData(0xe5c0, fontFamily: 'Lucide');
  /// lucide: hash
  static const hash = IconData(0xe0ef, fontFamily: 'Lucide');
  /// lucide: shield-plus
  static const health = IconData(0xe519, fontFamily: 'Lucide');
  /// lucide: circle-help
  static const help = IconData(0xe082, fontFamily: 'Lucide');
  /// lucide: history
  static const history = IconData(0xe1f5, fontFamily: 'Lucide');
  /// lucide: party-popper
  static const holiday = IconData(0xe343, fontFamily: 'Lucide');
  /// lucide: house
  static const home = IconData(0xe0f5, fontFamily: 'Lucide');
  /// lucide: hourglass
  static const hourglass = IconData(0xe296, fontFamily: 'Lucide');
  /// lucide: inbox
  static const inbox = IconData(0xe0f7, fontFamily: 'Lucide');
  /// lucide: info
  static const info = IconData(0xe0f9, fontFamily: 'Lucide');
  /// lucide: lightbulb
  static const insights = IconData(0xe1c2, fontFamily: 'Lucide');
  /// lucide: receipt-text
  static const invoice = IconData(0xe5ac, fontFamily: 'Lucide');
  /// lucide: key-round
  static const key = IconData(0xe4a3, fontFamily: 'Lucide');
  /// lucide: keyboard
  static const keyboard = IconData(0xe284, fontFamily: 'Lucide');
  /// lucide: hard-hat
  static const labour = IconData(0xe0ee, fontFamily: 'Lucide');
  /// lucide: layers
  static const layers = IconData(0xe529, fontFamily: 'Lucide');
  /// lucide: layout-panel-top
  static const layout = IconData(0xe471, fontFamily: 'Lucide');
  /// lucide: tree-palm
  static const leave = IconData(0xe281, fontFamily: 'Lucide');
  /// lucide: book-open
  static const ledger = IconData(0xe05f, fontFamily: 'Lucide');
  /// lucide: chart-line
  static const lineChart = IconData(0xe2a5, fontFamily: 'Lucide');
  /// lucide: link
  static const link = IconData(0xe102, fontFamily: 'Lucide');
  /// lucide: lock
  static const lock = IconData(0xe10b, fontFamily: 'Lucide');
  /// lucide: log-in
  static const login = IconData(0xe10d, fontFamily: 'Lucide');
  /// lucide: log-out
  static const logout = IconData(0xe10e, fontFamily: 'Lucide');
  /// lucide: tags
  static const loyalty = IconData(0xe35c, fontFamily: 'Lucide');
  /// lucide: mail
  static const mail = IconData(0xe10f, fontFamily: 'Lucide');
  /// lucide: user-cog
  static const manageAccounts = IconData(0xe342, fontFamily: 'Lucide');
  /// lucide: map-pin
  static const mapPin = IconData(0xe111, fontFamily: 'Lucide');
  /// lucide: wallet-cards
  static const membership = IconData(0xe4cc, fontFamily: 'Lucide');
  /// lucide: minus
  static const minus = IconData(0xe11c, fontFamily: 'Lucide');
  /// lucide: layout-grid
  static const modules = IconData(0xe0ff, fontFamily: 'Lucide');
  /// lucide: arrow-down-left
  static const moneyIn = IconData(0xe043, fontFamily: 'Lucide');
  /// lucide: arrow-up-right
  static const moneyOut = IconData(0xe04d, fontFamily: 'Lucide');
  /// lucide: moon-star
  static const moon = IconData(0xe410, fontFamily: 'Lucide');
  /// lucide: ellipsis
  static const more = IconData(0xe0b6, fontFamily: 'Lucide');
  /// lucide: ellipsis-vertical
  static const moreVert = IconData(0xe0b7, fontFamily: 'Lucide');
  /// lucide: map-pin-off
  static const notFound = IconData(0xe2a6, fontFamily: 'Lucide');
  /// lucide: sticky-note
  static const note = IconData(0xe303, fontFamily: 'Lucide');
  /// lucide: notebook-pen
  static const noteEdit = IconData(0xe596, fontFamily: 'Lucide');
  /// lucide: ticket-percent
  static const offer = IconData(0xe5b0, fontFamily: 'Lucide');
  /// lucide: wifi-off
  static const offline = IconData(0xe1af, fontFamily: 'Lucide');
  /// lucide: external-link
  static const openExternal = IconData(0xe0b9, fontFamily: 'Lucide');
  /// lucide: package
  static const package = IconData(0xe129, fontFamily: 'Lucide');
  /// lucide: circle-pause
  static const pause = IconData(0xe07f, fontFamily: 'Lucide');
  /// lucide: arrow-up-from-line
  static const payable = IconData(0xe45a, fontFamily: 'Lucide');
  /// lucide: banknote
  static const payroll = IconData(0xe052, fontFamily: 'Lucide');
  /// lucide: file-text
  static const payslip = IconData(0xe0cc, fontFamily: 'Lucide');
  /// lucide: file-down
  static const pdf = IconData(0xe318, fontFamily: 'Lucide');
  /// lucide: file-clock
  static const pending = IconData(0xe315, fontFamily: 'Lucide');
  /// lucide: users-round
  static const people = IconData(0xe46e, fontFamily: 'Lucide');
  /// lucide: percent
  static const percent = IconData(0xe132, fontFamily: 'Lucide');
  /// lucide: user-round
  static const person = IconData(0xe468, fontFamily: 'Lucide');
  /// lucide: user-plus
  static const personAdd = IconData(0xe1a2, fontFamily: 'Lucide');
  /// lucide: user-x
  static const personOff = IconData(0xe1a3, fontFamily: 'Lucide');
  /// lucide: user-search
  static const personSearch = IconData(0xe579, fontFamily: 'Lucide');
  /// lucide: phone
  static const phone = IconData(0xe133, fontFamily: 'Lucide');
  /// lucide: pin
  static const pin = IconData(0xe259, fontFamily: 'Lucide');
  /// lucide: rectangle-ellipsis
  static const pinCode = IconData(0xe21f, fontFamily: 'Lucide');
  /// lucide: badge-indian-rupee
  static const priceCheck = IconData(0xe511, fontFamily: 'Lucide');
  /// lucide: chart-spline
  static const profitLoss = IconData(0xe60d, fontFamily: 'Lucide');
  /// lucide: fingerprint
  static const punch = IconData(0xe2cb, fontFamily: 'Lucide');
  /// lucide: file-pen-line
  static const quote = IconData(0xe320, fontFamily: 'Lucide');
  /// lucide: circle
  static const radioOff = IconData(0xe076, fontFamily: 'Lucide');
  /// lucide: circle-dot
  static const radioOn = IconData(0xe345, fontFamily: 'Lucide');
  /// lucide: receipt
  static const receipt = IconData(0xe3d3, fontFamily: 'Lucide');
  /// lucide: arrow-down-to-line
  static const receivable = IconData(0xe455, fontFamily: 'Lucide');
  /// lucide: redo-2
  static const redo = IconData(0xe2a0, fontFamily: 'Lucide');
  /// lucide: refresh-cw
  static const refresh = IconData(0xe145, fontFamily: 'Lucide');
  /// lucide: user-round-check
  static const registered = IconData(0xe469, fontFamily: 'Lucide');
  /// lucide: file-chart-column
  static const report = IconData(0xe311, fontFamily: 'Lucide');
  /// lucide: undo-2
  static const returns = IconData(0xe2a1, fontFamily: 'Lucide');
  /// lucide: message-square-text
  static const reviews = IconData(0xe575, fontFamily: 'Lucide');
  /// lucide: list-checks
  static const rule = IconData(0xe1d0, fontFamily: 'Lucide');
  /// lucide: ruler
  static const ruler = IconData(0xe14b, fontFamily: 'Lucide');
  /// lucide: indian-rupee
  static const rupee = IconData(0xe0f8, fontFamily: 'Lucide');
  /// lucide: hand-coins
  static const sales = IconData(0xe5b8, fontFamily: 'Lucide');
  /// lucide: piggy-bank
  static const savings = IconData(0xe13a, fontFamily: 'Lucide');
  /// lucide: scan-barcode
  static const scan = IconData(0xe535, fontFamily: 'Lucide');
  /// lucide: search
  static const search = IconData(0xe151, fontFamily: 'Lucide');
  /// lucide: search-x
  static const searchOff = IconData(0xe4ad, fontFamily: 'Lucide');
  /// lucide: send
  static const send = IconData(0xe152, fontFamily: 'Lucide');
  /// lucide: settings
  static const settings = IconData(0xe154, fontFamily: 'Lucide');
  /// lucide: shield
  static const shield = IconData(0xe158, fontFamily: 'Lucide');
  /// lucide: clock-plus
  static const shiftAssign = IconData(0xe667, fontFamily: 'Lucide');
  /// lucide: arrow-down-up
  static const sort = IconData(0xe046, fontFamily: 'Lucide');
  /// lucide: sparkles
  static const sparkles = IconData(0xe412, fontFamily: 'Lucide');
  /// lucide: package-check
  static const stockAudit = IconData(0xe266, fontFamily: 'Lucide');
  /// lucide: store
  static const store = IconData(0xe3e4, fontFamily: 'Lucide');
  /// lucide: sun-medium
  static const sun = IconData(0xe2b1, fontFamily: 'Lucide');
  /// lucide: sunrise
  static const sunrise = IconData(0xe179, fontFamily: 'Lucide');
  /// lucide: headset
  static const support = IconData(0xe5bd, fontFamily: 'Lucide');
  /// lucide: arrow-up-down
  static const swapVertical = IconData(0xe37d, fontFamily: 'Lucide');
  /// lucide: rows-3
  static const table = IconData(0xe58a, fontFamily: 'Lucide');
  /// lucide: tag
  static const tag = IconData(0xe17f, fontFamily: 'Lucide');
  /// lucide: briefcase-business
  static const talent = IconData(0xe5d5, fontFamily: 'Lucide');
  /// lucide: pointer
  static const tap = IconData(0xe1e8, fontFamily: 'Lucide');
  /// lucide: users
  static const team = IconData(0xe1a4, fontFamily: 'Lucide');
  /// lucide: gavel
  static const terms = IconData(0xe0e0, fontFamily: 'Lucide');
  /// lucide: ticket
  static const ticket = IconData(0xe20f, fontFamily: 'Lucide');
  /// lucide: timer
  static const timer = IconData(0xe1e0, fontFamily: 'Lucide');
  /// lucide: calendar-check
  static const today = IconData(0xe2b7, fontFamily: 'Lucide');
  /// lucide: list-tree
  static const tree = IconData(0xe408, fontFamily: 'Lucide');
  /// lucide: trending-down
  static const trendingDown = IconData(0xe190, fontFamily: 'Lucide');
  /// lucide: trending-up
  static const trendingUp = IconData(0xe191, fontFamily: 'Lucide');
  /// lucide: trophy
  static const trophy = IconData(0xe373, fontFamily: 'Lucide');
  /// lucide: truck
  static const truck = IconData(0xe194, fontFamily: 'Lucide');
  /// lucide: sliders-horizontal
  static const tune = IconData(0xe29a, fontFamily: 'Lucide');
  /// lucide: undo-2
  static const undo = IconData(0xe2a1, fontFamily: 'Lucide');
  /// lucide: upload
  static const upload = IconData(0xe19e, fontFamily: 'Lucide');
  /// lucide: users
  static const users = IconData(0xe1a4, fontFamily: 'Lucide');
  /// lucide: badge-check
  static const verified = IconData(0xe241, fontFamily: 'Lucide');
  /// lucide: wallet
  static const wallet = IconData(0xe204, fontFamily: 'Lucide');
  /// lucide: warehouse
  static const warehouse = IconData(0xe3e6, fontFamily: 'Lucide');
  /// lucide: triangle-alert
  static const warning = IconData(0xe193, fontFamily: 'Lucide');
  /// lucide: wifi
  static const wifi = IconData(0xe1ae, fontFamily: 'Lucide');
  /// lucide: briefcase
  static const work = IconData(0xe062, fontFamily: 'Lucide');
  /// lucide: circle-x
  static const xCircle = IconData(0xe084, fontFamily: 'Lucide');
  /// lucide: zap
  static const zap = IconData(0xe1b4, fontFamily: 'Lucide');
}
