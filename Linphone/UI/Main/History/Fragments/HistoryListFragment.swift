/*
 * Copyright (c) 2010-2023 Belledonne Communications SARL.
 *
 * This file is part of linphone-iphone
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

// swiftlint:disable line_length

import SwiftUI
import linphonesw

struct HistoryListFragment: View {
	
	@ObservedObject var contactsManager = ContactsManager.shared
	@ObservedObject private var telecomManager = TelecomManager.shared
	
	@EnvironmentObject var historyListViewModel: HistoryListViewModel
	
	@Binding var showingSheet: Bool
	@Binding var text: String
	
	var body: some View {
		VStack(spacing: 0) {
			callLogsFilterTabs
			
			List {
				ForEach(historyListViewModel.callLogs) { historyModel in
					HistoryRow(historyModel: historyModel, showingSheet: $showingSheet)
				}
				
				if !historyListViewModel.callLogsFilter.isEmpty && !historyListViewModel.missedCallsOnly {
					if !contactsManager.lastSearch.isEmpty {
						HStack(alignment: .center) {
							Text("contacts_list_all_contacts_title")
								.default_text_style_800(styleSize: 16)
							
							Spacer()
						}
						.listRowSeparator(.hidden)
						.listRowBackground(Color.clear)
					}
					
					ContactsListFragment(showingSheet: .constant(false), startCallFunc: { addr in
						withAnimation {
							telecomManager.doCallOrJoinConf(address: addr)
						}
					})
					
					if !contactsManager.lastSearchSuggestions.isEmpty {
						HStack(alignment: .center) {
							Text("generic_address_picker_suggestions_list_title")
								.default_text_style_800(styleSize: 16)
							
							Spacer()
						}
						.listRowSeparator(.hidden)
						.listRowBackground(Color.clear)
						
						suggestionsList
					}
				}
			}
			.listStyle(.plain)
			.telreiClearList()
			.overlay(
				VStack {
					if historyListViewModel.callLogs.isEmpty &&
						(
							historyListViewModel.callLogsFilter.isEmpty ||
							historyListViewModel.missedCallsOnly ||
							(!historyListViewModel.callLogsFilter.isEmpty &&
							 contactsManager.lastSearch.isEmpty &&
							 contactsManager.lastSearchSuggestions.isEmpty)
						) {
						TelreiEmptyState(icon: "phone", title: !text.isEmpty ? "list_filter_no_result_found" : (historyListViewModel.missedCallsOnly ? "history_list_empty_missed_history" : "history_list_empty_history"))
					}
				}
					.padding(.all)
			)
			.onDisappear {
				if !historyListViewModel.callLogsFilter.isEmpty {
					historyListViewModel.resetFilterCallLogs()
				}
				historyListViewModel.setMissedCallsOnly(false)
			}
		}
		.onAppear {
			historyListViewModel.setMissedCallsOnly(false)
		}
		.navigationTitle("")
		.navigationBarHidden(true)
	}
	
	var callLogsFilterTabs: some View {
		HStack(spacing: 6) {
			callLogsFilterTab(title: "history_list_filter_all", isSelected: !historyListViewModel.missedCallsOnly) {
				historyListViewModel.setMissedCallsOnly(false)
			}
			
			callLogsFilterTab(title: "history_list_filter_missed", isSelected: historyListViewModel.missedCallsOnly) {
				historyListViewModel.setMissedCallsOnly(true)
			}
			
			Spacer(minLength: 0)
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 12)
		.overlay(alignment: .bottom) {
			Color.telreiEdge.frame(height: 1)
		}
	}
	
	func callLogsFilterTab(title: LocalizedStringKey, isSelected: Bool, action: @escaping () -> Void) -> some View {
		Button(action: action) {
			Text(title)
				.font(Font.custom("Inter-SemiBold", size: 14))
				.foregroundStyle(isSelected ? Color.white : Color.grayMain2c600)
				.lineLimit(1)
				.minimumScaleFactor(0.8)
				.padding(.horizontal, 17)
				.frame(height: 32)
				.background(Capsule().fill(isSelected ? Color.telreiBlue : Color.clear))
				.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.accessibilityAddTraits(isSelected ? .isSelected : [])
	}
	
	var suggestionsList: some View {
		ForEach(0..<contactsManager.lastSearchSuggestions.count, id: \.self) { index in
			Button {
				if let address = contactsManager.lastSearchSuggestions[index].address {
					withAnimation {
						telecomManager.doCallOrJoinConf(address: address)
					}
				}
			} label: {
				HStack {
					if index < contactsManager.lastSearchSuggestions.count
						&& contactsManager.lastSearchSuggestions[index].address != nil {
						if contactsManager.lastSearchSuggestions[index].address!.domain != AppServices.corePreferences.defaultDomain {
							Image(uiImage: contactsManager.textToImage(
								firstName: String(contactsManager.lastSearchSuggestions[index].address!.asStringUriOnly().dropFirst(4)),
								lastName: ""))
							.resizable()
							.frame(width: 45, height: 45)
							.clipShape(Circle())
							
							Text(String(contactsManager.lastSearchSuggestions[index].address!.asStringUriOnly().dropFirst(4)))
								.default_text_style(styleSize: 16)
								.lineLimit(1)
								.frame(maxWidth: .infinity, alignment: .leading)
								.foregroundStyle(Color.orangeMain500)
						} else {
							if let address = contactsManager.lastSearchSuggestions[index].address {
								let nameTmp = address.displayName
								?? address.username
								?? String(address.asStringUriOnly().dropFirst(4))
								
								Image(uiImage: contactsManager.textToImage(
									firstName: nameTmp,
									lastName: ""))
								.resizable()
								.frame(width: 45, height: 45)
								.clipShape(Circle())
								
								Text(nameTmp)
									.default_text_style(styleSize: 16)
									.lineLimit(1)
									.frame(maxWidth: .infinity, alignment: .leading)
									.foregroundStyle(Color.orangeMain500)
							}
						}
					} else {
						Image("profil-picture-default")
							.resizable()
							.frame(width: 45, height: 45)
							.clipShape(Circle())
						
						Text("username_error")
							.default_text_style(styleSize: 16)
							.frame(maxWidth: .infinity, alignment: .leading)
							.foregroundStyle(Color.orangeMain500)
					}
				}
			}
			.buttonStyle(.borderless)
			.listRowSeparator(.hidden)
			.listRowBackground(Color.clear)
		}
	}
}

struct HistoryRow: View {
	@ObservedObject var contactsManager = ContactsManager.shared
	@ObservedObject private var telecomManager = TelecomManager.shared
	
	@EnvironmentObject var historyListViewModel: HistoryListViewModel
	
	@ObservedObject var historyModel: HistoryModel
	
	@Binding var showingSheet: Bool
	
	private var isMissed: Bool {
		!historyModel.isOutgoing && historyModel.status == .Missed
	}

	var body: some View {
		HStack {
			HStack {
				if !historyModel.isConf {
					if historyModel.avatarModel != nil {
						Avatar(contactAvatarModel: historyModel.avatarModel!, avatarSize: 44)
					} else {
						if !historyModel.addressName.isEmpty {
							Image(uiImage: contactsManager.textToImage(
								firstName: historyModel.addressName,
								lastName: historyModel.addressName.components(separatedBy: " ").count > 1
								? historyModel.addressName.components(separatedBy: " ")[1]
								: ""))
							.resizable()
							.frame(width: 44, height: 44)
							.clipShape(Circle())
						} else {
							VStack {
								Image("profil-picture-default")
									.renderingMode(.template)
									.resizable()
									.frame(width: 28, height: 28)
									.foregroundStyle(Color.grayMain2c600)
							}
							.frame(width: 44, height: 44)
							.background(Color.grayMain2c200)
							.clipShape(Circle())
						}
					}
				} else {
					VStack {
						Image("video-conference")
							.renderingMode(.template)
							.resizable()
							.frame(width: 28, height: 28)
							.foregroundStyle(Color.grayMain2c600)
					}
					.frame(width: 44, height: 44)
					.background(Color.grayMain2c200)
					.clipShape(Circle())
				}
				
				VStack(spacing: 0) {
					Spacer()
					if !historyModel.isConf {
						Text(verbatim: historyModel.addressName.telreiNumber)
							.font(.telreiSemi(16))
							.foregroundStyle(isMissed ? Color.telreiMissed : Color.telreiText)
							.frame(maxWidth: .infinity, alignment: .leading)
							.lineLimit(1)
					} else {
						Text(historyModel.subject)
							.default_text_style(styleSize: 14)
							.frame(maxWidth: .infinity, alignment: .leading)
							.lineLimit(1)
					}
					
					HStack {
						Image(historyListViewModel.getCallIconResId(callStatus: historyModel.status, isOutgoing: historyModel.isOutgoing))
							.resizable()
							.frame(
								width: historyListViewModel.getCallIconResId(callStatus: historyModel.status, isOutgoing: historyModel.isOutgoing).contains("rejected") ? 12 : 8,
								height: historyListViewModel.getCallIconResId(callStatus: historyModel.status, isOutgoing: historyModel.isOutgoing).contains("rejected") ? 6 : 8)
						Text(verbatim: (isMissed ? String(localized: "history_list_filter_missed") + ", " : "") + historyListViewModel.getCallTime(startDate: historyModel.startDate))
							.font(.telreiBody(13))
							.foregroundStyle(Color.telreiSoft)
							.frame(maxWidth: .infinity, alignment: .leading)
						
						Spacer()
					}
					
					Spacer()
				}
				
				if !historyModel.isConf {
					Image("phone")
						.renderingMode(.template)
						.resizable()
						.frame(width: 21, height: 21)
						.foregroundStyle(Color.telreiSky)
						.padding(.all, 10)
						.contentShape(Rectangle())
						.highPriorityGesture(
							TapGesture()
								.onEnded { _ in
									withAnimation {
										doCall(historyModel: historyModel)
										SharedMainViewModel.shared.displayedCall = nil
									}
								}
						)
				}
			}
		}
		.frame(height: 50)
		.buttonStyle(.borderless)
		.padding(.vertical, 9)
		.padding(.horizontal, 16)
		.overlay(alignment: .bottom) {
			Color.telreiLine.frame(height: 1)
		}
		.contentShape(Rectangle())
		.telreiRow()
		.onTapGesture {
			withAnimation {
				SharedMainViewModel.shared.displayedCall = historyModel
			}
		}
		.onLongPressGesture(minimumDuration: 0.2) {
			historyListViewModel.selectedCall = historyModel
			showingSheet.toggle()
		}
	}
	
	func doCall(historyModel: HistoryModel) {
		telecomManager.doCallOrJoinConf(address: historyModel.addressLinphone)
	}
}

#Preview {
	HistoryListFragment(showingSheet: .constant(false), text: .constant(""))
}

// swiftlint:enable line_length
