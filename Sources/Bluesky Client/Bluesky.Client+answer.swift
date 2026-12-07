import Byte
import HTTP
import HTTP_Client
import IETF_RFC_3986
import IETF_RFC_9110

extension Bluesky.Client {
    /// The status and the body of the answer to one request.
    func answer(
        _ method: IETF.RFC.`9110`.Method,
        _ address: String,
        bearer: String? = nil,
        type: String? = nil,
        content: [UInt8]? = nil
    ) async throws(Error) -> (status: Int, bytes: [UInt8]) {
        var headers = [IETF.RFC.`9110`.Field(name: .init(unchecked: "Accept"), value: .init(unchecked: "application/json"))]
        if let bearer {
            headers.append(IETF.RFC.`9110`.Field(name: .init(unchecked: "Authorization"), value: .init(unchecked: "Bearer " + bearer)))
        }
        if let type {
            headers.append(IETF.RFC.`9110`.Field(name: .init(unchecked: "Content-Type"), value: .init(unchecked: type)))
        }
        let request = IETF.RFC.`9110`.Message.Request(
            method: method,
            target: .resource(IETF.RFC.`3986`.URI(unchecked: address)),
            headers: .init(headers),
            content: content.map { bytes in bytes.map { Byte($0) } }
        )
        let response: IETF.RFC.`9110`.Message.Response<[Byte]>
        do throws(HTTP.Client.Error) {
            response = try await client.send(request)
        } catch {
            throw .unreachable(error)
        }
        return (Int(response.status.code), (response.content ?? []).map(\.bitPattern))
    }

    /// The body of a 2xx answer to one request; any other answer is ``Error/refused(status:failure:)``.
    func body(
        _ method: IETF.RFC.`9110`.Method,
        _ address: String,
        bearer: String? = nil,
        type: String? = nil,
        content: [UInt8]? = nil
    ) async throws(Error) -> [UInt8] {
        let answer = try await answer(method, address, bearer: bearer, type: type, content: content)
        guard (200..<300).contains(answer.status) else {
            throw .refused(status: answer.status, failure: try? Bluesky.Atproto.Failure(answer.bytes))
        }
        return answer.bytes
    }

    /// What `read` makes of bytes, with its failure as this client's.
    func reading<Value>(_ read: () throws(Bluesky.Atproto.Unreadable) -> Value) throws(Error) -> Value {
        do throws(Bluesky.Atproto.Unreadable) {
            return try read()
        } catch {
            throw .unreadable(error)
        }
    }
}
