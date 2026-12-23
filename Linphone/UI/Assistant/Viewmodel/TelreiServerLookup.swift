/*
 * Telrei server lookup.
 *
 * This file is part of Telrei for iPhone, a modified version of linphone-iphone.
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

import Foundation
import dnssd
import linphonesw

/// The client only types their domain (for example laaa.telrei.com).
/// DNS says which Telrei server that domain lives on:
///  1. SRV record _sips._tcp.<domain>
///  2. CNAME record of <domain>
/// The answer must be a host under .telrei.com. There is no built-in server.
/// The app then connects to that host by name over TLS.
enum TelreiServerLookup {
	static let defaultPort = 5061
	private static let allowedSuffix = ".telrei.com"
	private static let timeout: TimeInterval = 4
	
	struct Server: Equatable {
		let host: String
		let port: Int
	}
	
	/// Removes every space, line break and invisible character, wherever it is in the text.
	/// Extensions, domains and Telrei passwords never contain any.
	static func stripInvisible(_ raw: String) -> String {
		var result = String.UnicodeScalarView()
		for scalar in raw.unicodeScalars {
			switch scalar.properties.generalCategory {
			case .format, .control, .spaceSeparator, .lineSeparator, .paragraphSeparator:
				continue
			default:
				if scalar.value == 0x2800 || scalar.value == 0x3164 { continue }
				result.append(scalar)
			}
		}
		return String(result)
	}
	
	static func clean(_ raw: String) -> String {
		var value = stripInvisible(raw).lowercased()
		if value.hasPrefix("sips:") { value = String(value.dropFirst(5)) }
		if value.hasPrefix("sip:") { value = String(value.dropFirst(4)) }
		if let at = value.firstIndex(of: "@") { value = String(value[value.index(after: at)...]) }
		if let colon = value.firstIndex(of: ":") { value = String(value[..<colon]) }
		while value.hasSuffix(".") { value.removeLast() }
		return value
	}
	
	static func allowed(_ host: String) -> Bool {
		return host.hasSuffix(allowedSuffix) && host.count > allowedSuffix.count
	}
	
	static func serverAddress(_ server: Server) throws -> Address {
		let address = try Factory.Instance.createAddress(addr: "sip:\(server.host):\(server.port)")
		try address.setTransport(newValue: .Tls)
		return address
	}
	
	/// Waits for the network: never call this on the main queue.
	static func find(_ domainRaw: String) -> Server? {
		let domain = clean(domainRaw)
		guard !domain.isEmpty, domain.contains(".") else { return nil }
		
		let services = query("_sips._tcp." + domain, type: kDNSServiceType_SRV)
			.compactMap { data -> (priority: Int, weight: Int, port: Int, host: String)? in
				guard data.count > 6, let host = readName(data, from: 6), allowed(host) else { return nil }
				return (word(data, 0), word(data, 2), word(data, 4), host)
			}
			.sorted { $0.priority != $1.priority ? $0.priority < $1.priority : $0.weight > $1.weight }
		if let best = services.first {
			Log.info("[Telrei Server Lookup] SRV record for [\(domain)] names server [\(best.host):\(best.port)]")
			return Server(host: best.host, port: best.port > 0 ? best.port : defaultPort)
		}
		
		for data in query(domain, type: kDNSServiceType_CNAME) {
			if let host = readName(data, from: 0), allowed(host) {
				Log.info("[Telrei Server Lookup] CNAME record for [\(domain)] names server [\(host)]")
				return Server(host: host, port: defaultPort)
			}
		}
		
		Log.warn("[Telrei Server Lookup] DNS names no Telrei server for [\(domain)]")
		return nil
	}
	
	/// Checks every Telrei account again, in case a client domain was moved to another server.
	/// If DNS does not answer, the account keeps the server it used last time.
	static func refreshAccounts() {
		CoreContext.shared.doOnCoreQueue { core in
			var domains = Set<String>()
			for account in core.accountList {
				let host = (account.params?.serverAddress?.domain ?? "").lowercased()
				let domain = (account.params?.identityAddress?.domain ?? "").lowercased()
				if allowed(host) && !domain.isEmpty { domains.insert(domain) }
			}
			guard !domains.isEmpty else { return }
			DispatchQueue.global(qos: .utility).async {
				for domain in domains {
					guard let server = find(domain) else { continue }
					CoreContext.shared.doOnCoreQueue { core in
						move(domain: domain, to: server, core: core)
					}
				}
			}
		}
	}
	
	private static func move(domain: String, to server: Server, core: Core) {
		for account in core.accountList {
			guard let params = account.params, (params.identityAddress?.domain ?? "").lowercased() == domain else { continue }
			let current = params.serverAddress
			let currentHost = (current?.domain ?? "").lowercased()
			if !allowed(currentHost) || (currentHost == server.host && current?.port == server.port) { continue }
			guard let address = try? serverAddress(server), let newParams = params.clone() else { continue }
			Log.info("[Telrei Server Lookup] [\(domain)] moved from [\(currentHost)] to [\(server.host)], updating account")
			try? newParams.setServeraddress(newValue: address)
			try? newParams.setRoutesaddresses(newValue: [address])
			account.params = newParams
		}
	}
	
	// MARK: DNS
	
	private final class Answers {
		var records: [[UInt8]] = []
		var done = false
	}
	
	private static func query(_ name: String, type: Int) -> [[UInt8]] {
		let answers = Answers()
		var service: DNSServiceRef?
		let callback: DNSServiceQueryRecordReply = { _, flags, _, error, _, _, _, length, data, _, context in
			guard let context = context else { return }
			let answers = Unmanaged<Answers>.fromOpaque(context).takeUnretainedValue()
			if error == DNSServiceErrorType(kDNSServiceErr_NoError), let data = data, length > 0 {
				let bytes = data.assumingMemoryBound(to: UInt8.self)
				answers.records.append(Array(UnsafeBufferPointer(start: bytes, count: Int(length))))
			}
			if (flags & DNSServiceFlags(kDNSServiceFlagsMoreComing)) == 0 { answers.done = true }
		}
		let context = Unmanaged.passUnretained(answers).toOpaque()
		let flags = DNSServiceFlags(kDNSServiceFlagsTimeout | kDNSServiceFlagsReturnIntermediates)
		let error = DNSServiceQueryRecord(&service, flags, 0, name + ".", UInt16(type), UInt16(kDNSServiceClass_IN), callback, context)
		guard error == DNSServiceErrorType(kDNSServiceErr_NoError), let running = service else {
			Log.warn("[Telrei Server Lookup] Can't ask DNS for [\(name)]: \(error)")
			return []
		}
		defer { DNSServiceRefDeallocate(running) }
		
		let deadline = Date().addingTimeInterval(timeout)
		var descriptor = pollfd(fd: DNSServiceRefSockFD(running), events: Int16(POLLIN), revents: 0)
		while !answers.done {
			let left = deadline.timeIntervalSinceNow
			if left <= 0 { break }
			if poll(&descriptor, 1, Int32(left * 1000)) <= 0 { break }
			if DNSServiceProcessResult(running) != DNSServiceErrorType(kDNSServiceErr_NoError) { break }
		}
		return withExtendedLifetime(answers) { answers.records }
	}
	
	private static func word(_ data: [UInt8], _ at: Int) -> Int {
		return Int(data[at]) << 8 | Int(data[at + 1])
	}
	
	/// Record data from the system never uses compressed names.
	private static func readName(_ data: [UInt8], from start: Int) -> String? {
		var labels: [String] = []
		var position = start
		while position < data.count {
			let length = Int(data[position])
			if length == 0 { return labels.isEmpty ? nil : labels.joined(separator: ".").lowercased() }
			if length > 63 || position + 1 + length > data.count { return nil }
			guard let label = String(bytes: data[(position + 1)...(position + length)], encoding: .utf8) else { return nil }
			labels.append(label)
			position += length + 1
		}
		return nil
	}
}
