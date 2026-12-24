/*
 * Copyright (c) 2026 Telrei Technologies LLC.
 *
 * This file is part of Telrei for iPhone, based on Linphone
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

import SwiftUI
import linphonesw

/// Pages of the main screen. 0 to 3 are the ones the rest of the app already uses.
enum TelreiPage {
	static let contacts = 0
	static let recents = 1
	static let messages = 2
	static let meetings = 3
	static let keypad = 4
	static let settings = 5
}

// MARK: - Tab bar

struct TelreiTabBar: View {
	@ObservedObject var sharedMainViewModel = SharedMainViewModel.shared
	
	var vertical = false
	let select: (Int) -> Void
	
	var body: some View {
		if vertical {
			VStack(spacing: 2) {
				Spacer(minLength: 0)
				tabs
				Spacer(minLength: 0)
			}
			.frame(width: 84)
		} else {
			HStack(spacing: 0) {
				tabs
			}
			.padding(.horizontal, 5)
			.frame(height: 68)
			.background(Capsule().fill(Color(hex: "#EE0B1F47")))
			.overlay(Capsule().strokeBorder(Color.telreiEdge, lineWidth: 1))
			.shadow(color: Color(hex: "#99030A1C"), radius: 17, y: 10)
			.frame(maxWidth: 520)
			.padding(.horizontal, 14)
		}
	}
	
	@ViewBuilder
	private var tabs: some View {
		tab(TelreiPage.keypad, icon: "dialer", title: "telrei_keypad", badge: 0, identifier: "bottom_bar_keypad_button")
		tab(TelreiPage.recents, icon: "clock", title: "bottom_navigation_calls_label", badge: sharedMainViewModel.missedCallsCount, identifier: "bottom_bar_calls_button")
		tab(TelreiPage.contacts, icon: "users", title: "bottom_navigation_contacts_label", badge: 0, identifier: "bottom_bar_contacts_button")
		if !sharedMainViewModel.disableChatFeature {
			tab(TelreiPage.messages, icon: "chat-teardrop-text", title: "bottom_navigation_conversations_label", badge: sharedMainViewModel.unreadMessages, identifier: "bottom_bar_chat_button")
		}
		if !sharedMainViewModel.disableMeetingFeature {
			tab(TelreiPage.meetings, icon: "video-conference", title: "bottom_navigation_meetings_label", badge: 0, identifier: "bottom_bar_meetings_button")
		}
		tab(TelreiPage.settings, icon: "gear", title: "settings_title", badge: 0, identifier: "bottom_bar_settings_button")
	}
	
	private func tab(_ page: Int, icon: String, title: LocalizedStringKey, badge: Int, identifier: String) -> some View {
		let isOn = sharedMainViewModel.indexView == page
		return Button {
			select(page)
		} label: {
			VStack(spacing: 4) {
				Image(icon)
					.renderingMode(.template)
					.resizable()
					.scaledToFit()
					.frame(width: 23, height: 23)
				Text(title)
					.font(.telreiSemi(10.5))
					.lineLimit(1)
					.minimumScaleFactor(0.75)
			}
			.foregroundStyle(isOn ? Color.telreiText : Color(hex: "#B9CDEE"))
			.frame(maxWidth: .infinity)
			.frame(height: 58)
			.background(
				ZStack {
					if isOn {
						Capsule()
							.fill(LinearGradient(colors: [Color(hex: "#1A5FC9"), Color.telreiBlue], startPoint: .leading, endPoint: .trailing))
							.shadow(color: Color.telreiBlue.opacity(0.4), radius: 9, y: 4)
					}
				}
			)
			.overlay(alignment: .top) {
				if badge > 0 {
					Text(verbatim: badge < 100 ? String(badge) : "99+")
						.font(.telreiSemi(10))
						.foregroundStyle(Color.telreiText)
						.padding(.horizontal, 5)
						.frame(minWidth: 18, minHeight: 18)
						.background(Capsule().fill(page == TelreiPage.recents ? Color.redDanger500 : Color.telreiBlue))
						.offset(x: 14, y: 4)
				}
			}
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.accessibilityIdentifier(identifier)
		.accessibilityAddTraits(isOn ? .isSelected : [])
	}
}

// MARK: - Page header and search

struct TelreiPageHeader<Trailing: View>: View {
	let title: LocalizedStringKey
	@ViewBuilder let trailing: () -> Trailing
	
	var body: some View {
		HStack(spacing: 9) {
			Text(title)
				.font(.telreiTitle(29))
				.foregroundStyle(Color.telreiText)
				.lineLimit(1)
				.minimumScaleFactor(0.7)
				.accessibilityAddTraits(.isHeader)
			Spacer(minLength: 8)
			trailing()
		}
		.frame(height: 48)
		.padding(.horizontal, 20)
		.padding(.top, 6)
	}
}

struct TelreiSearchField: View {
	let hint: LocalizedStringKey
	@Binding var text: String
	var isFocused: FocusState<Bool>.Binding
	let cancel: () -> Void
	
	var body: some View {
		HStack(spacing: 11) {
			Image("magnifying-glass")
				.renderingMode(.template)
				.resizable()
				.frame(width: 20, height: 20)
				.foregroundStyle(Color.telreiSoft)
			TextField("", text: $text, prompt: Text(hint).foregroundColor(Color.telreiSoft))
				.font(.telreiBody(16))
				.foregroundStyle(Color.telreiText)
				.tint(Color.telreiBlue)
				.disableAutocorrection(true)
				.textInputAutocapitalization(.never)
				.submitLabel(.search)
				.focused(isFocused)
			if isFocused.wrappedValue || !text.isEmpty {
				Button(action: cancel) {
					Image("x")
						.renderingMode(.template)
						.resizable()
						.frame(width: 18, height: 18)
						.foregroundStyle(Color.telreiSoft)
						.padding(8)
						.contentShape(Rectangle())
				}
				.accessibilityLabel(Text("dialog_cancel"))
			}
		}
		.padding(.leading, 18)
		.padding(.trailing, 10)
		.frame(height: 46)
		.background(Capsule().fill(Color.telreiField))
		.overlay(Capsule().strokeBorder(isFocused.wrappedValue ? Color.telreiBlue : Color.telreiEdge, lineWidth: 1))
		.contentShape(Capsule())
		.onTapGesture {
			isFocused.wrappedValue = true
		}
		.padding(.horizontal, 20)
		.padding(.top, 10)
	}
}

// MARK: - Line status

struct TelreiStatusPill: View {
	@ObservedObject var model: AccountModel
	
	private var isBusy: Bool {
		model.registrationState == .Progress || model.registrationState == .Refreshing
	}
	
	private var color: Color {
		if model.registrationState == .Ok { return Color.telreiGreen }
		return isBusy ? Color.orangeWarning600 : Color.redDanger500
	}
	
	private var label: LocalizedStringKey {
		if model.registrationState == .Ok { return "telrei_online" }
		return isBusy ? "telrei_connecting" : "telrei_offline"
	}
	
	var body: some View {
		Button {
			if model.registrationState != .Ok {
				model.refreshRegiter()
			}
		} label: {
			HStack(spacing: 8) {
				Circle()
					.fill(color)
					.frame(width: 9, height: 9)
					.shadow(color: color, radius: 5)
				Text(label)
					.font(.telreiBody(13))
				Text(verbatim: "Ext. \(model.usernaneAvatar)")
					.font(.telreiSemi(13))
			}
			.foregroundStyle(Color(hex: "#DBE7FB"))
			.lineLimit(1)
			.padding(.horizontal, 13)
			.frame(height: 34)
			.background(Capsule().fill(Color.telreiGlass))
			.overlay(Capsule().strokeBorder(Color.telreiEdge, lineWidth: 1))
		}
		.buttonStyle(.plain)
	}
}

// MARK: - Keypad

struct TelreiKeypadView: View {
	@ObservedObject private var coreContext = CoreContext.shared
	@ObservedObject private var telecomManager = TelecomManager.shared
	@StateObject private var startCallViewModel = StartCallViewModel()
	@State private var justTypedPlus = false
	@State private var calledVoicemail = false
	
	private let rows: [[(String, String)]] = [
		[("1", ""), ("2", "ABC"), ("3", "DEF")],
		[("4", "GHI"), ("5", "JKL"), ("6", "MNO")],
		[("7", "PQRS"), ("8", "TUV"), ("9", "WXYZ")],
		[("*", ""), ("0", "+"), ("#", "")]
	]
	
	var body: some View {
		GeometryReader { geometry in
			let key = max(50, min(80, min((geometry.size.height - 232) / 5, (geometry.size.width - 104) / 3)))
			let gap = key * 0.33
			
			VStack(spacing: 0) {
				HStack {
					TelreiLogo(width: 104)
					Spacer()
					if let account = coreContext.accounts.first(where: { $0.isDefaultAccount }) ?? coreContext.accounts.first {
						TelreiStatusPill(model: account)
					}
				}
				.padding(.horizontal, 20)
				.padding(.top, 6)
				.frame(height: 54)
				
				Spacer(minLength: 0)
				
				Text(verbatim: startCallViewModel.searchField.isEmpty ? " " : startCallViewModel.searchField.telreiNumber)
					.font(.telreiTitle(32))
					.foregroundStyle(Color.telreiText)
					.lineLimit(1)
					.minimumScaleFactor(0.5)
					.truncationMode(.head)
					.frame(maxWidth: .infinity)
					.frame(height: 48)
					.padding(.horizontal, 24)
					.contentShape(Rectangle())
					.contextMenu {
						Button {
							paste()
						} label: {
							Text("telrei_paste")
						}
					}
					.accessibilityIdentifier("keypad_number")
				
				SignalSweep(width: min(290, geometry.size.width - 80))
				
				VStack(spacing: gap * 0.52) {
					ForEach(rows.indices, id: \.self) { row in
						HStack(spacing: gap) {
							ForEach(rows[row], id: \.0) { item in
								keyButton(item.0, letters: item.1, size: key)
							}
						}
					}
					
					HStack(spacing: gap) {
						Button {
							dial("*97")
						} label: {
							smallIcon("voicemail", size: key)
						}
						.accessibilityLabel(Text("telrei_voicemail"))
						
						Button {
							callPressed()
						} label: {
							Image("phone")
								.renderingMode(.template)
								.resizable()
								.frame(width: key * 0.42, height: key * 0.42)
								.foregroundStyle(Color.telreiText)
								.frame(width: key, height: key)
								.background(Circle().fill(LinearGradient.telreiBright))
								.shadow(color: Color.telreiBlue.opacity(0.6), radius: 17)
						}
						.accessibilityLabel(Text("contact_call_action"))
						.accessibilityIdentifier("keypad_call_button")
						
						smallIcon("backspace-fill", size: key)
							.opacity(startCallViewModel.searchField.isEmpty ? 0.35 : 1)
							.onTapGesture {
								startCallViewModel.searchField = String(startCallViewModel.searchField.dropLast())
							}
							.onLongPressGesture(minimumDuration: 0.4) {
								startCallViewModel.searchField = ""
							}
							.accessibilityLabel(Text("telrei_delete"))
							.accessibilityAddTraits(.isButton)
					}
					.buttonStyle(TelreiPressStyle())
				}
				.padding(.top, 12)
				
				Spacer(minLength: 0)
			}
			.frame(width: geometry.size.width, height: geometry.size.height)
		}
#if DEBUG
		.onAppear {
			if let number = UserDefaults.standard.string(forKey: "telrei_number") {
				startCallViewModel.searchField = number
			}
		}
#endif
	}
	
	private func smallIcon(_ name: String, size: CGFloat) -> some View {
		Image(name)
			.renderingMode(.template)
			.resizable()
			.scaledToFit()
			.foregroundStyle(Color(hex: "#C0D1EE"))
			.frame(width: 29, height: 29)
			.frame(width: size, height: size)
			.contentShape(Rectangle())
	}
	
	private func keyButton(_ digit: String, letters: String, size: CGFloat) -> some View {
		Button {
			press(digit)
		} label: {
			TelreiKeyFace(digit: digit, letters: letters, size: size)
		}
		.buttonStyle(TelreiPressStyle())
		.simultaneousGesture(
			LongPressGesture(minimumDuration: 0.5).onEnded { _ in
				if digit == "0" {
					startCallViewModel.searchField += "+"
					justTypedPlus = true
				} else if digit == "1" && startCallViewModel.searchField.isEmpty {
					calledVoicemail = true
					dial("*97")
				}
			}
		)
		.accessibilityLabel(Text(verbatim: digit))
	}
	
	private func press(_ digit: String) {
		// Holding 0 already typed the plus sign
		if digit == "0" && startCallViewModel.searchField.hasSuffix("+") && justTypedPlus {
			justTypedPlus = false
			return
		}
		justTypedPlus = false
		if digit == "1" && calledVoicemail {
			calledVoicemail = false
			return
		}
		startCallViewModel.searchField += digit
	}
	
	private func paste() {
		let allowed = Set("0123456789*#+")
		let text = (UIPasteboard.general.string ?? "").filter { allowed.contains($0) }
		if !text.isEmpty {
			startCallViewModel.searchField = String(text.prefix(40))
		}
	}
	
	private func dial(_ number: String) {
		CoreContext.shared.doOnCoreQueue { core in
			if let address = core.interpretUrl(url: number, applyInternationalPrefix: false) {
				TelecomManager.shared.doCallOrJoinConf(address: address)
			}
		}
	}
	
	private func callPressed() {
		switch RedialHelper.onCallButtonPressed(
			currentInput: startCallViewModel.searchField,
			lastManuallyDialedNumber: AppServices.corePreferences.lastManuallyDialedNumber
		) {
		case .displayLastDialedNumber(let number):
			startCallViewModel.searchField = number
		case .doNothing:
			break
		case .call:
			startCallViewModel.interpretAndStartCall()
			startCallViewModel.searchField = ""
		}
	}
}

struct TelreiKeyFace: View {
	let digit: String
	let letters: String
	let size: CGFloat
	
	var body: some View {
		VStack(spacing: 0) {
			Text(verbatim: digit)
				.font(.telreiMedium(size * 0.39))
				.foregroundStyle(Color.telreiText)
				.offset(y: digit == "*" ? size * 0.05 : 0)
			if !letters.isEmpty {
				Text(verbatim: letters)
					.font(.telreiMedium(size * 0.135))
					.tracking(letters == "+" ? 0 : 2)
					.foregroundStyle(Color(hex: "#9DB4DA"))
			}
		}
		.frame(width: size, height: size)
		.background(
			ZStack {
				Circle().fill(LinearGradient.telreiKey)
				Circle().strokeBorder(Color.telreiEdge, lineWidth: 1)
			}
		)
		.contentShape(Circle())
	}
}

// MARK: - Settings page

struct TelreiSettingsView: View {
	@ObservedObject private var coreContext = CoreContext.shared
	@ObservedObject var accountProfileViewModel: AccountProfileViewModel
	
	@Binding var isShowAccountProfileFragment: Bool
	@Binding var isShowSettingsFragment: Bool
	@Binding var isShowRecordingsListFragment: Bool
	@Binding var isShowHelpFragment: Bool
	@Binding var isShowLoginFragment: Bool
	
	private var version: String {
		Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
	}
	
	var body: some View {
		VStack(spacing: 0) {
			TelreiPageHeader(title: "settings_title") {
				EmptyView()
			}
			
			ScrollView {
				VStack(spacing: 16) {
					ForEach(Array(coreContext.accounts.enumerated()), id: \.offset) { index, account in
						TelreiAccountCard(model: account) {
							accountProfileViewModel.accountModelIndex = index
							withAnimation {
								isShowAccountProfileFragment = true
							}
						}
					}
					
					VStack(spacing: 0) {
						row("wrench", "telrei_app_settings") { isShowSettingsFragment = true }
						line
						if !AppServices.corePreferences.disableCallRecordings {
							row("record-fill", "recordings_title") { isShowRecordingsListFragment = true }
							line
						}
						row("plus-circle", "telrei_add_extension") { isShowLoginFragment = true }
						line
						row("question", "help_title") { isShowHelpFragment = true }
					}
					.telreiGlass()
					
					VStack(spacing: 6) {
						TelreiLogo(width: 92)
						Text(verbatim: "Version \(version)")
							.font(.telreiBody(13))
							.foregroundStyle(Color.telreiSoft)
					}
					.padding(.top, 14)
				}
				.frame(maxWidth: 600)
				.frame(maxWidth: .infinity)
				.padding(.horizontal, 20)
				.padding(.top, 14)
				.padding(.bottom, 20)
			}
		}
	}
	
	private var line: some View {
		Color.telreiLine.frame(height: 1)
	}
	
	private func row(_ icon: String, _ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
		Button {
			withAnimation {
				action()
			}
		} label: {
			HStack(spacing: 14) {
				Image(icon)
					.renderingMode(.template)
					.resizable()
					.scaledToFit()
					.frame(width: 22, height: 22)
					.foregroundStyle(Color.telreiSky)
				Text(title)
					.font(.telreiSemi(16))
					.foregroundStyle(Color.telreiText)
				Spacer()
				Image("caret-right")
					.renderingMode(.template)
					.resizable()
					.frame(width: 18, height: 18)
					.foregroundStyle(Color.telreiSoft)
			}
			.padding(.horizontal, 18)
			.frame(height: 60)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
	}
}

struct TelreiAccountCard: View {
	@ObservedObject var model: AccountModel
	let open: () -> Void
	
	private var name: String {
		model.displayNameAvatar.isEmpty || model.displayNameAvatar == model.usernaneAvatar
		? "Extension \(model.usernaneAvatar)"
		: model.displayNameAvatar
	}
	
	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			HStack(spacing: 14) {
				Image(uiImage: ContactsManager.shared.textToImage(firstName: name, lastName: ""))
					.resizable()
					.frame(width: 54, height: 54)
					.clipShape(Circle())
				VStack(alignment: .leading, spacing: 3) {
					Text(verbatim: name)
						.font(.telreiTitle(19))
						.foregroundStyle(Color.telreiText)
						.lineLimit(1)
					Text(verbatim: model.address.components(separatedBy: "@").last ?? "")
						.font(.telreiBody(13.5))
						.foregroundStyle(Color.telreiSoft)
						.lineLimit(1)
				}
				Spacer(minLength: 0)
				Image("caret-right")
					.renderingMode(.template)
					.resizable()
					.frame(width: 18, height: 18)
					.foregroundStyle(Color.telreiSoft)
			}
			TelreiStatusPill(model: model)
		}
		.padding(18)
		.telreiGlass()
		.contentShape(Rectangle())
		.onTapGesture(perform: open)
	}
}
