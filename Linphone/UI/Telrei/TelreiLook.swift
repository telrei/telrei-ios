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

// MARK: - Colors

extension Color {
	static let telreiSurface = Color(hex: "#0A1C40")
	static let telreiPanel = Color(hex: "#10264F")
	static let telreiGlass = Color(hex: "#D90A1C40")
	static let telreiField = Color(hex: "#D90A1B3F")
	static let telreiEdge = Color(hex: "#3A62A8")
	static let telreiLine = Color(hex: "#24417A")
	static let telreiText = Color(hex: "#F1F6FF")
	static let telreiSoft = Color(hex: "#A9BFE2")
	static let telreiBlue = Color(hex: "#2997FF")
	static let telreiSky = Color(hex: "#7FBCFF")
	static let telreiBubble = Color(hex: "#1A6FD8")
	static let telreiGreen = Color(hex: "#35D07F")
	static let telreiMissed = Color(hex: "#FF8A8A")
}

extension LinearGradient {
	static let telreiKey = LinearGradient(colors: [Color(hex: "#1D3A72"), Color(hex: "#122A57")], startPoint: .topLeading, endPoint: .bottomTrailing)
	static let telreiBright = LinearGradient(colors: [Color(hex: "#4FB0FF"), Color(hex: "#1677E0")], startPoint: .topLeading, endPoint: .bottomTrailing)
	static let telreiHangUp = LinearGradient(colors: [Color(hex: "#FF6166"), Color(hex: "#DC3A40")], startPoint: .topLeading, endPoint: .bottomTrailing)
	static let telreiTagline = LinearGradient(colors: [Color(hex: "#FFFFFF"), Color(hex: "#8FCBFF"), Color(hex: "#2997FF")], startPoint: .leading, endPoint: .trailing)
}

extension Font {
	static func telreiTitle(_ size: CGFloat) -> Font { Font.custom("Poppins-Bold", size: size) }
	static func telreiMedium(_ size: CGFloat) -> Font { Font.custom("Inter-Medium", size: size) }
	static func telreiSemi(_ size: CGFloat) -> Font { Font.custom("Inter-SemiBold", size: size) }
	static func telreiBody(_ size: CGFloat) -> Font { Font.custom("Inter-Regular", size: size) }
}

// MARK: - Addresses

extension String {
	/// What people see of an address: "202" and not "sip:202@company.telrei.com"
	var telreiShort: String {
		var value = self
		if value.lowercased().hasPrefix("sips:") {
			value = String(value.dropFirst(5))
		} else if value.lowercased().hasPrefix("sip:") {
			value = String(value.dropFirst(4))
		}
		return value.components(separatedBy: "@").first ?? value
	}
	
	/// "company.telrei.com" from "<sip:201@company.telrei.com;transport=tls>"
	var telreiDomain: String {
		let end = components(separatedBy: "@").last ?? self
		return String(end.prefix { !">;:?".contains($0) })
	}
	
	/// "5550100187" becomes "(555) 010-0187", anything else stays as it was typed
	var telreiNumber: String {
		var digits = self
		var prefix = ""
		if digits.hasPrefix("+1") && digits.count == 12 {
			digits = String(digits.dropFirst(2))
			prefix = "+1 "
		} else if digits.hasPrefix("1") && digits.count == 11 {
			digits = String(digits.dropFirst(1))
			prefix = "1 "
		}
		guard digits.count == 10, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return self }
		let area = digits.prefix(3)
		let middle = digits.dropFirst(3).prefix(3)
		let last = digits.suffix(4)
		return "\(prefix)(\(area)) \(middle)-\(last)"
	}
}

// MARK: - Background and logo

struct SignalBackground: View {
	var image = "telrei-calm"
	
	var body: some View {
		GeometryReader { geometry in
			Image(image)
				.resizable()
				.scaledToFill()
				.frame(width: geometry.size.width, height: geometry.size.height)
				.clipped()
		}
		.background(Color.telreiSurface)
		.ignoresSafeArea()
		.accessibilityHidden(true)
	}
}

struct TelreiLogo: View {
	let width: CGFloat
	
	var body: some View {
		Image("telrei-logo")
			.resizable()
			.scaledToFit()
			.frame(width: width)
			.accessibilityLabel(Text(verbatim: "Telrei"))
	}
}

/// The thin signal line that sits under a title
struct SignalSweep: View {
	let width: CGFloat
	
	private struct Sweep: Shape {
		func path(in rect: CGRect) -> Path {
			let w = rect.width / 380
			let h = rect.height / 34
			var path = Path()
			path.move(to: CGPoint(x: 12 * w, y: 25 * h))
			path.addQuadCurve(to: CGPoint(x: 366 * w, y: 13.2 * h), control: CGPoint(x: 190 * w, y: -3 * h))
			path.addLine(to: CGPoint(x: 366 * w, y: 15.4 * h))
			path.addQuadCurve(to: CGPoint(x: 12 * w, y: 25 * h), control: CGPoint(x: 190 * w, y: 5 * h))
			path.closeSubpath()
			return path
		}
	}
	
	var body: some View {
		ZStack {
			Sweep().fill(Color.telreiBlue).blur(radius: 5)
			Sweep().fill(Color(hex: "#7CC4FF"))
			Circle()
				.fill(Color(hex: "#FFFFFF"))
				.frame(width: 6, height: 6)
				.position(x: width * 367 / 380, y: width * 34 / 380 * 14.3 / 34)
		}
		.frame(width: width, height: width * 34 / 380)
		.accessibilityHidden(true)
	}
}

// MARK: - Panels, buttons and fields

extension View {
	func telreiGlass(_ radius: CGFloat = 24) -> some View {
		self
			.background(Color.telreiGlass)
			.clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
			.overlay(
				RoundedRectangle(cornerRadius: radius, style: .continuous)
					.strokeBorder(Color.telreiEdge, lineWidth: 1)
			)
	}
	
	/// Lists show the signal lines behind them
	@ViewBuilder
	func telreiClearList() -> some View {
		if #available(iOS 16.0, *) {
			self.scrollContentBackground(.hidden)
		} else {
			self.onAppear {
				UITableView.appearance().backgroundColor = .clear
			}
		}
	}
	
	/// The rounded panel that holds a list on the main pages
	func telreiListCard() -> some View {
		self
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.telreiGlass()
			.padding(.horizontal, 16)
			.padding(.top, 14)
	}
	
	func telreiRow() -> some View {
		self
			.listRowInsets(EdgeInsets())
			.listRowSeparator(.hidden)
			.listRowBackground(Color.clear)
	}
	
	func telreiField(focused: Bool) -> some View {
		self
			.font(.telreiBody(16))
			.foregroundStyle(Color.telreiText)
			.tint(Color.telreiBlue)
			.padding(.horizontal, 16)
			.frame(height: 50)
			.background(Color.telreiField)
			.clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
			.overlay(
				RoundedRectangle(cornerRadius: 14, style: .continuous)
					.strokeBorder(focused ? Color.telreiBlue : Color.telreiEdge, lineWidth: focused ? 1.5 : 1)
			)
	}
}

struct TelreiPressStyle: ButtonStyle {
	func makeBody(configuration: Configuration) -> some View {
		configuration.label
			.scaleEffect(configuration.isPressed ? 0.93 : 1)
			.brightness(configuration.isPressed ? 0.12 : 0)
			.animation(.easeOut(duration: 0.12), value: configuration.isPressed)
	}
}

/// The small round buttons in the page headers
struct TelreiRoundIcon: View {
	let icon: String
	var bright = false
	
	var body: some View {
		Image(icon)
			.renderingMode(.template)
			.resizable()
			.scaledToFit()
			.foregroundStyle(Color.telreiText)
			.frame(width: 21, height: 21)
			.frame(width: 42, height: 42)
			.background(
				ZStack {
					if bright {
						Circle().fill(LinearGradient.telreiBright)
					} else {
						Circle().fill(Color.telreiGlass)
					}
					Circle().strokeBorder(Color.telreiEdge, lineWidth: 1)
				}
			)
			.contentShape(Circle())
	}
}

/// Round button with its name under it, used in calls and on contacts
struct TelreiAction: View {
	let icon: String
	let title: LocalizedStringKey
	var bright = false
	var on = false
	var size: CGFloat = 62
	
	var body: some View {
		VStack(spacing: 7) {
			Image(icon)
				.renderingMode(.template)
				.resizable()
				.scaledToFit()
				.foregroundStyle(on ? Color.telreiSurface : Color.telreiText)
				.frame(width: size * 0.42, height: size * 0.42)
				.frame(width: size, height: size)
				.background(
					ZStack {
						if on {
							Circle().fill(Color.telreiText)
						} else if bright {
							Circle().fill(LinearGradient.telreiBright)
						} else {
							Circle().fill(LinearGradient.telreiKey)
						}
						Circle().strokeBorder(Color.telreiEdge, lineWidth: 1)
					}
				)
				.shadow(color: Color.telreiBlue.opacity(bright ? 0.5 : 0), radius: 13)
			
			Text(title)
				.font(.telreiBody(13))
				.foregroundStyle(Color(hex: "#C0D1EE"))
				.lineLimit(1)
				.minimumScaleFactor(0.8)
		}
		.frame(minWidth: size + 10)
		.contentShape(Rectangle())
	}
}

struct TelreiSendIcon: View {
	let on: Bool
	
	var body: some View {
		Image("paper-plane-tilt")
			.renderingMode(.template)
			.resizable()
			.frame(width: 21, height: 21)
			.rotationEffect(.degrees(45))
			.offset(x: -1)
			.foregroundStyle(on ? Color.telreiText : Color.telreiSoft)
			.frame(width: 42, height: 42)
			.background(
				ZStack {
					if on {
						Circle().fill(LinearGradient.telreiBright)
					} else {
						Circle().fill(LinearGradient.telreiKey)
					}
				}
			)
			.accessibilityLabel(Text("telrei_send"))
	}
}

/// Soft rings around a face, like a signal going out
struct TelreiRings: View {
	let size: CGFloat
	
	var body: some View {
		ZStack {
			Circle().fill(Color.telreiBlue.opacity(0.10)).frame(width: size * 1.48, height: size * 1.48)
			Circle().fill(Color.telreiBlue.opacity(0.20)).frame(width: size * 1.28, height: size * 1.28)
			Circle().fill(Color.telreiBlue.opacity(0.42)).frame(width: size * 1.13, height: size * 1.13)
		}
		.accessibilityHidden(true)
	}
}

struct TelreiEmptyState: View {
	let icon: String
	let title: LocalizedStringKey
	
	var body: some View {
		VStack(spacing: 0) {
			Spacer()
			ZStack {
				TelreiRings(size: 84)
				Image(icon)
					.renderingMode(.template)
					.resizable()
					.scaledToFit()
					.foregroundStyle(Color.telreiText)
					.frame(width: 36, height: 36)
					.frame(width: 84, height: 84)
					.background(Circle().fill(LinearGradient.telreiBright))
			}
			Text(title)
				.font(.telreiTitle(18))
				.foregroundStyle(Color.telreiText)
				.multilineTextAlignment(.center)
				.padding(.top, 22)
				.padding(.horizontal, 24)
			SignalSweep(width: 170)
				.padding(.top, 2)
			Spacer()
			Spacer()
		}
		.frame(maxWidth: .infinity)
	}
}
