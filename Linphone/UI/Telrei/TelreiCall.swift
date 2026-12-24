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
import AVFAudio
import linphonesw

/// The screen for a normal phone call (one person, audio)
struct TelreiCallScreen: View {
	@ObservedObject private var telecomManager = TelecomManager.shared
	@EnvironmentObject private var callViewModel: CallViewModel
	
	let geometry: GeometryProxy
	
	@Binding var showingDialer: Bool
	@Binding var audioRouteSheet: Bool
	@Binding var mediaEncryptedSheet: Bool
	@Binding var callStatisticsSheet: Bool
	@Binding var isShowStartCallFragment: Bool
	@Binding var isShowCallsListFragment: Bool
	@Binding var optionsAudioRoute: Int
	
	@State private var isSpeakerOn = false
	
	private let routeChanged = NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)
	
	private var isOnHold: Bool {
		callViewModel.isPaused || telecomManager.isPausedByRemote
	}
	
	var body: some View {
		let height = geometry.size.height
		let faceSize = max(72, min(128, height * 0.15))
		let buttonSize: CGFloat = height < 640 ? 54 : 62
		
		VStack(spacing: 0) {
			topBar
			
			Spacer(minLength: faceSize * 0.28)
			
			ZStack {
				TelreiRings(size: faceSize)
				if let avatar = callViewModel.avatarModel {
					Avatar(contactAvatarModel: avatar, avatarSize: faceSize, hidePresence: true)
				}
			}
			.frame(width: faceSize, height: faceSize)
			
			Text(verbatim: callViewModel.displayName.telreiNumber)
				.font(.telreiTitle(30))
				.foregroundStyle(Color.telreiText)
				.lineLimit(1)
				.minimumScaleFactor(0.6)
				.padding(.top, faceSize * 0.32)
				.accessibilityIdentifier("call_name")
			
			let number = callViewModel.remoteAddressCleanedString.telreiShort
			if !number.isEmpty && number != callViewModel.displayName {
				Text(verbatim: number.count <= 5 ? "Ext. \(number)" : number.telreiNumber)
					.font(.telreiBody(15.5))
					.foregroundStyle(Color.telreiSoft)
					.padding(.top, 2)
			}
			
			callState
				.padding(.top, 8)
			
			encryption
				.padding(.top, 6)
			
			Spacer(minLength: 12)
			
			buttons(size: buttonSize)
			
			Button {
				callViewModel.terminateCall()
			} label: {
				Image("phone-disconnect")
					.renderingMode(.template)
					.resizable()
					.frame(width: 34, height: 34)
					.foregroundStyle(Color.telreiText)
					.frame(width: 76, height: 76)
					.background(Circle().fill(LinearGradient.telreiHangUp))
					.shadow(color: Color.redDanger500.opacity(0.5), radius: 14, y: 6)
			}
			.buttonStyle(TelreiPressStyle())
			.accessibilityLabel(Text("call_action_hang_up"))
			.accessibilityIdentifier("call_hang_up")
			.padding(.top, 20)
			.padding(.bottom, geometry.safeAreaInsets.bottom > 0 ? 14 : 22)
		}
		.padding(.horizontal, 20)
		.frame(maxWidth: 520)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.background(SignalBackground())
		.onAppear {
			updateSpeaker()
			callViewModel.enforceEarpieceIfNeeded()
		}
		.onReceive(routeChanged) { _ in
			DispatchQueue.main.async {
				updateSpeaker()
				callViewModel.enforceEarpieceIfNeeded()
			}
		}
		.onReceive(callViewModel.timer) { _ in
			callViewModel.timeElapsed = callViewModel.currentCall?.duration ?? 0
		}
	}
	
	// MARK: Top
	
	private var topBar: some View {
		ZStack {
			TelreiLogo(width: 118)
			
			HStack {
				Button {
					withAnimation {
						telecomManager.callDisplayed = false
					}
				} label: {
					TelreiRoundIcon(icon: "caret-down")
				}
				.accessibilityLabel(Text("telrei_back_to_app"))
				
				Spacer()
				
				Menu {
					if !AppServices.corePreferences.disableCallRecordings && !telecomManager.outgoingCallStarted && !isOnHold {
						Button {
							callViewModel.toggleRecording()
						} label: {
							Label(callViewModel.isRecording ? "telrei_stop_recording" : "call_action_record_call", systemImage: callViewModel.isRecording ? "stop.circle" : "record.circle")
						}
					}
					Button {
						callViewModel.getCallsList()
						withAnimation {
							isShowCallsListFragment = true
						}
					} label: {
						Label("call_action_go_to_calls_list", systemImage: "list.bullet")
					}
					Button {
						callStatisticsSheet = true
					} label: {
						Label("telrei_call_quality", systemImage: "chart.bar")
					}
				} label: {
					TelreiRoundIcon(icon: "dots-three-vertical")
				}
				.accessibilityLabel(Text("telrei_more"))
			}
		}
		.frame(height: 56)
		.padding(.top, 4)
	}
	
	// MARK: State
	
	@ViewBuilder
	private var callState: some View {
		HStack(spacing: 10) {
			if telecomManager.outgoingCallStarted {
				Text("telrei_calling")
			} else if callViewModel.isPaused {
				Text("telrei_on_hold")
			} else if telecomManager.isPausedByRemote {
				Text("telrei_held_by_other")
			} else {
				Text(verbatim: callViewModel.timeElapsed.convertDurationToString())
			}
			
			if callViewModel.isRecording {
				HStack(spacing: 5) {
					Circle().fill(Color.redDanger500).frame(width: 9, height: 9)
					Text("telrei_recording").font(.telreiSemi(13))
				}
				.foregroundStyle(Color.telreiMissed)
			}
			
			if callViewModel.callsCounter > 1 {
				Button {
					callViewModel.getCallsList()
					withAnimation {
						isShowCallsListFragment = true
					}
				} label: {
					Text(verbatim: "\(callViewModel.callsCounter) calls")
						.font(.telreiSemi(13))
						.foregroundStyle(Color.telreiText)
						.padding(.horizontal, 11)
						.frame(height: 27)
						.background(Capsule().fill(LinearGradient.telreiBright))
				}
			}
		}
		.font(.telreiTitle(22))
		.foregroundStyle(Color(hex: "#6FBCFF"))
		.lineLimit(1)
		.minimumScaleFactor(0.7)
		.frame(height: 32)
	}
	
	@ViewBuilder
	private var encryption: some View {
		Button {
			mediaEncryptedSheet = true
		} label: {
			HStack(spacing: 7) {
				if telecomManager.outgoingCallStarted {
					Text(verbatim: " ")
				} else if callViewModel.isMediaEncrypted {
					Image("lock-simple")
						.renderingMode(.template)
						.resizable()
						.frame(width: 16, height: 16)
					Text("telrei_encrypted_call")
				} else if callViewModel.isNotEncrypted {
					Image("lock-simple-open")
						.renderingMode(.template)
						.resizable()
						.frame(width: 16, height: 16)
					Text("call_not_encrypted")
				} else {
					Text("call_waiting_for_encryption_info")
				}
			}
			.font(.telreiBody(14))
			.foregroundStyle(callViewModel.isNotEncrypted && !telecomManager.outgoingCallStarted ? Color.orangeWarning600 : Color.telreiSoft)
			.frame(height: 22)
		}
		.buttonStyle(.plain)
		.disabled(telecomManager.outgoingCallStarted)
	}
	
	// MARK: Buttons
	
	private func buttons(size: CGFloat) -> some View {
		VStack(spacing: size > 58 ? 14 : 10) {
			HStack(spacing: 0) {
				button(callViewModel.micMutted ? "microphone-slash" : "microphone", "telrei_mute", on: callViewModel.micMutted, size: size) {
					callViewModel.toggleMuteMicrophone()
				}
				button("dialer", "telrei_keypad", size: size, disabled: telecomManager.outgoingCallStarted) {
					showingDialer = true
				}
				button("speaker-high", "telrei_speaker", on: isSpeakerOn, size: size, disabled: callViewModel.hasAudioRouteRestriction) {
					speakerPressed()
				}
			}
			HStack(spacing: 0) {
				button(callViewModel.isPaused ? "play" : "pause", callViewModel.isPaused ? "telrei_resume" : "telrei_hold", on: callViewModel.isPaused, size: size,
					   disabled: telecomManager.outgoingCallStarted || telecomManager.isPausedByRemote) {
					callViewModel.togglePause()
				}
				button("phone-transfer", "call_action_blind_transfer", size: size, disabled: telecomManager.outgoingCallStarted) {
					withAnimation {
						callViewModel.isTransferInsteadCall = true
						isShowStartCallFragment = true
					}
				}
				button("plus", "telrei_add_call", size: size, disabled: telecomManager.outgoingCallStarted) {
					withAnimation {
						isShowStartCallFragment = true
					}
				}
			}
		}
		.padding(.horizontal, 12)
		.padding(.top, size > 58 ? 20 : 14)
		.padding(.bottom, size > 58 ? 16 : 12)
		.telreiGlass()
	}
	
	private func button(
		_ icon: String,
		_ title: LocalizedStringKey,
		on: Bool = false,
		size: CGFloat,
		disabled: Bool = false,
		action: @escaping () -> Void
	) -> some View {
		Button(action: action) {
			TelreiAction(icon: icon, title: title, on: on, size: size)
				.frame(maxWidth: .infinity)
		}
		.buttonStyle(TelreiPressStyle())
		.disabled(disabled)
		.opacity(disabled ? 0.4 : 1)
	}
	
	private func updateSpeaker() {
		let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
		isSpeakerOn = outputs.contains { $0.portType == .builtInSpeaker }
		if isSpeakerOn {
			optionsAudioRoute = 2
		} else if outputs.contains(where: { $0.portType.rawValue.contains("Bluetooth") }) {
			optionsAudioRoute = 3
		} else {
			optionsAudioRoute = 1
		}
	}
	
	private func speakerPressed() {
		let session = AVAudioSession.sharedInstance()
		if let inputs = session.availableInputs, inputs.contains(where: { $0.portType.rawValue.contains("Bluetooth") }) {
			audioRouteSheet = true
			return
		}
		do {
			try session.overrideOutputAudioPort(isSpeakerOn ? .none : .speaker)
		} catch {
			Log.error("[TelreiCallScreen] The speaker could not be changed: \(error)")
		}
	}
}

/// Keypad during a call: tones go to the other side
struct TelreiTonePad: View {
	@Binding var typed: String
	let send: (String) -> Void
	let close: () -> Void
	
	private let rows: [[(String, String)]] = [
		[("1", ""), ("2", "ABC"), ("3", "DEF")],
		[("4", "GHI"), ("5", "JKL"), ("6", "MNO")],
		[("7", "PQRS"), ("8", "TUV"), ("9", "WXYZ")],
		[("*", ""), ("0", "+"), ("#", "")]
	]
	
	var body: some View {
		GeometryReader { geometry in
			let key = max(44, min(72, (geometry.size.height - 130) / 4.5))
			
			VStack(spacing: 0) {
				Capsule()
					.fill(Color.telreiEdge)
					.frame(width: 60, height: 5)
					.padding(.vertical, 12)
				
				ZStack {
					Text(verbatim: typed.isEmpty ? " " : typed)
						.font(.telreiTitle(25))
						.foregroundStyle(Color.telreiText)
						.lineLimit(1)
						.truncationMode(.head)
						.padding(.horizontal, 60)
					HStack {
						Spacer()
						Button(action: close) {
							Image("x")
								.renderingMode(.template)
								.resizable()
								.frame(width: 22, height: 22)
								.foregroundStyle(Color.telreiSoft)
								.padding(12)
						}
						.accessibilityLabel(Text("dialog_close"))
					}
				}
				.frame(height: 40)
				.padding(.horizontal, 10)
				
				VStack(spacing: key * 0.14) {
					ForEach(rows.indices, id: \.self) { row in
						HStack(spacing: key * 0.4) {
							ForEach(rows[row], id: \.0) { item in
								Button {
									typed += item.0
									send(item.0)
								} label: {
									TelreiKeyFace(digit: item.0, letters: item.1, size: key)
								}
								.buttonStyle(TelreiPressStyle())
								.accessibilityLabel(Text(verbatim: item.0))
							}
						}
					}
				}
				.padding(.top, 10)
				
				Spacer(minLength: 0)
			}
			.frame(maxWidth: .infinity)
		}
		.background(Color.telreiSurface)
	}
}
