import Foundation
import Darwin

enum AgentCLI {
    static func geometryTable(_ rows: [AgentGeometryShortcut], heading: String) -> String {
        func row(_ name: String, _ key: String, _ action: String) -> String {
            name + String(repeating: " ", count: max(2, 22-name.count)) +
            key + String(repeating: " ", count: max(2, 14-key.count)) + action
        }
        return ([row("--geometry", heading, "Action")] + rows.map { row($0.name, $0.shortcut, $0.title) })
            .joined(separator: "\n")
    }
    static let geometryHelp = """
    Window geometry (case-sensitive). ⌃ Control  ⌥ Option  ⇧ Shift  ⌘ Command  ↩ Return
    One-eighth cycles around a 4 × 2 grid. Use eighthsNext or eighthsPrevious.
    Replace example IDs with current values from status and windows:
    \(example)
    Configured bindings: window-factory geometry --table (omit --table for JSON)

    \(geometryTable(AgentGeometryShortcut.list { $0.standard }, heading: "Default"))
    """
    static let example = """
      window-factory status --table
      window-factory windows --display 1 --space 42 --table
      window-factory window --action geometry --window 7 --display 1 --space 42 --geometry eighthsNext --wait
    """
    static let quickStart = """
    Window Factory — find a window, then act on its ID
    Run Window Factory with Settings → General → Agent access enabled.
    Replace 1, 42 and 7 below with the display, Space and window IDs you find.
    \(example)
    Check result.job.status for succeeded and result.job.tools.frame for placement.
    Run window-factory geometry --help for names and default shortcuts.
    Use --table on status, windows or geometry for a short view. Omit it for JSON.
    """
    static let improvementHelp = """
      window-factory improvement-codex-create-project --name NAME --repository PATH --request-id UUID
      window-factory improvement-codex-new-chat --codex-project SERVER_UUID --repository PATH --request-id UUID
      window-factory improvement-codex-projects
      window-factory improvement-codex-chats --codex-project SERVER_UUID
      window-factory improvement-connect --codex-project SERVER_UUID --thread CHAT_UUID [--confirm]
        Connect uses the desktop context; --confirm explicitly assigns an unfiled repository chat.
      window-factory improvement-disconnect
      window-factory improvement-send --improvement UUID [--request-id UUID]
      window-factory improvement-remove --improvement UUID --confirm
        Direct send uses the saved chat, no clipboard or additional Send. Removal hides only the local note.
      window-factory improvement-agent [--repository PATH] [--destination PATH|app]
      window-factory improvement-prepare --improvement UUID
      window-factory improvement-create-project --destination NEW_FOLDER
      window-factory improvement-open --improvement UUID
      window-factory improvement-link --improvement UUID --handoff UUID --thread UUID
        Prepare copies the prompt. Open also navigates to Codex; select/create the project, start a new chat, paste and send.
        The old improvement-dispatch background route is disabled.
      window-factory improvements [--improvement UUID | --offset N]
      window-factory improvement-submit --text TEXT [--context TEXT] [--request-id UUID]
      window-factory improvement-update --improvement UUID --revision N --state STATE --note TEXT [--target-build N]
        States: queued, working, needs-input, implemented (requires target build), declined
        Improvement records are immediate local operations; no desktop context or --wait.
    """
    static let windowHelp = """
      window-factory window --action ACTION --window ID --display ID --space ID [--wait]
        Actions: geometry (--geometry COMMAND), focus, stash, restore-stash,
                 move-space (follow) or send-space (stay here) with --direction -1|1, accordion
    """
    static let help = """
    \(quickStart)

    Discover and inspect
      window-factory status | capabilities | layouts | apps | tiling-status | layout-export
      window-factory windows --display ID --space ID [--table]
      window-factory geometry [--table]   (configured shortcuts)
      window-factory window --help | geometry --help   (offline reference)
      window-factory improvements --help   (report issues and manage handoffs)

    Window and desktop actions
    \(windowHelp)
      window-factory show-applications | show-layouts   (bring the shared window forward)
      window-factory capture --name NAME --display ID --space ID [--replace] [--wait]
      window-factory restore|establish --name NAME --display ID --space ID [--wait]
      window-factory app-open|new-window --bundle-id ID --display ID --space ID [--wait]
      window-factory tiling --action ACTION --display ID --space ID [--wait]
        Actions: enable, disable, pause, resume, balance, restore-positions,
                 select|float|rejoin|swap (--window ID),
                 split (--split UUID, --ratio 0.15...0.85 and/or --axis columns|rows),
                 options (--gap 0...48, --margin 0...48, --axis columns|rows)
      window-factory layout-rename --name NAME --new-name NAME --display ID --space ID [--wait]
      window-factory layout-delete --name NAME --confirm --display ID --space ID [--wait]
      window-factory layout-order --names-json '["First","Second"]' --display ID --space ID [--wait]
      window-factory layout-import --input CATALOG.json --display ID --space ID [--wait]
      window-factory job|cancel --job UUID [--wait]
    Options: --request-id UUID, --instance UUID, --wait-seconds 1...300
    Desktop mutations require the current display/Space IDs from status. Reuse a request ID
    only for the identical request. Accepted jobs are not completed operations.
    Agent access and permission grants remain controlled in Settings.

    \(geometryHelp)
    """
    static func helpText(_ args: [String]) -> String? {
        switch args {
        case []: return quickStart + "\nRun window-factory --help for commands."
        case ["--help"], ["help"]: return help
        case ["improvements","--help"], ["help","improvements"]: return improvementHelp
        case ["status","--help"], ["windows","--help"], ["help","status"], ["help","windows"]: return quickStart
        case ["geometry","--help"], ["help","geometry"], ["window","--action","geometry","--help"]:
            return geometryHelp
        case ["window","--help"], ["help","window"]:
            return windowHelp + "\n\n" + geometryHelp
        default: return nil
        }
    }
    static func table(_ result: AgentPayload?, for command: AgentCommand) throws -> String {
        func frame(_ rect: Frame) -> String {
            String(format:"%.0f,%.0f  %.0f×%.0f",rect.x,rect.y,rect.w,rect.h)
        }
        switch command {
        case .status:
            if let status=result?.status {
                let header = "Agent access \(status.agentAccess ? "on" : "off")   Accessibility \(status.accessibility ? "allowed" : "required")   Busy \(status.busy ? "yes" : "no")"
                let rows = status.desktops.map { "\($0.display)\t\($0.space)\t\(frame($0.frame))" }
                return ([header,"Display\tSpace\tX,Y  Width×Height"] + rows).joined(separator:"\n")
            }
        case .windows:
            if let windows=result?.windows {
                if windows.isEmpty { return "No eligible windows on this desktop." }
                let rows = windows.map { window in
                    let app = "\(window.appName) (\(window.bundleID))".components(separatedBy:.controlCharacters).joined(separator:" ")
                    return "\(window.id)\t\(frame(window.frame))\t\(app)"
                }
                return (["Window\tX,Y  Width×Height\tApplication"] + rows).joined(separator:"\n")
            }
        case .geometry:
            if let rows=result?.geometryShortcuts, let enabled=result?.geometryShortcutsEnabled {
                return "Geometry shortcuts \(enabled ? "on" : "off")\n" + geometryTable(rows, heading:"Configured")
            }
        default: break
        }
        throw AgentFailure("unavailable","No table available for this response. Try window-factory --help.")
    }
    struct Invocation {var request: AgentRequest;var waitSeconds=0;var table=false}
    static func parse(_ args: [String]) throws -> Invocation {
        guard let first=args.first,let command=AgentCommand(rawValue:first) else {throw AgentFailure("invalid_command","Use --help to list commands.")}
        var request=AgentRequest(command:command),wait=0,index=1,seen=Set<String>()
        while index<args.count {
            let flag=args[index];guard seen.insert(flag).inserted else {throw AgentFailure("invalid_arguments","Duplicate option: \(flag)")};index+=1
            if flag=="--table" {
                guard [.status,.windows,.geometry].contains(command) else {
                    throw AgentFailure("invalid_arguments","Use --table only with status, windows or geometry.")
                }
                continue
            }
            if flag=="--confirm" {request.confirm=true;continue}
            if flag=="--replace" {request.replace=true;continue}
            if flag=="--wait" {wait=60;continue}
            if flag=="--geometry" && (index==args.count || args[index].hasPrefix("--")) {
                throw AgentFailure.invalidGeometry
            }
            guard index<args.count else {throw AgentFailure("invalid_arguments","Missing value for \(flag).")}
            let value=args[index];index+=1
            switch flag {
            case "--handoff":guard let id=UUID(uuidString:value) else{throw AgentFailure("invalid_arguments","Invalid handoff ID.")};request.handoffID=id
            case "--thread":guard let id=UUID(uuidString:value) else{throw AgentFailure("invalid_arguments","Invalid chat ID.")};request.threadID=id
            case "--repository":request.repository=value
            case "--codex-project":request.codexProjectID=value
            case "--destination":request.destinationRepository=value
            case "--text":request.text=value
            case "--context":request.context=value
            case "--state":request.state=value
            case "--note":request.note=value
            case "--improvement":guard let id=UUID(uuidString:value) else{throw AgentFailure("invalid_arguments","Invalid improvement ID.")};request.improvementID=id
            case "--revision":guard let n=Int(value),n>=0 else{throw AgentFailure("invalid_arguments","Invalid revision.")};request.revision=n
            case "--offset":guard let n=Int(value),n>=0 else{throw AgentFailure("invalid_arguments","Invalid offset.")};request.offset=n
            case "--target-build":guard let n=Int(value),n>0 else{throw AgentFailure("invalid_arguments","Invalid build.")};request.targetBuild=n
            case "--bundle-id":request.bundleID=value
            case "--action":request.action=value
            case "--geometry":request.geometry=value
            case "--axis":request.axis=value
            case "--new-name":request.newName=value
            case "--window":guard let id=UInt32(value),id>0 else{throw AgentFailure("invalid_arguments","Invalid window ID.")};request.windowID=id
            case "--direction":guard let n=Int(value) else{throw AgentFailure("invalid_arguments","Invalid direction.")};request.direction=n
            case "--split":guard let id=UUID(uuidString:value) else{throw AgentFailure("invalid_arguments","Invalid split ID.")};request.splitID=id
            case "--ratio":guard let n=Double(value) else{throw AgentFailure("invalid_arguments","Invalid ratio.")};request.ratio=n
            case "--gap":guard let n=Double(value) else{throw AgentFailure("invalid_arguments","Invalid gap.")};request.gap=n
            case "--margin":guard let n=Double(value) else{throw AgentFailure("invalid_arguments","Invalid margin.")};request.margin=n
            case "--names-json":guard let data=value.data(using:.utf8),let names=try? JSONDecoder().decode([String].self,from:data) else{throw AgentFailure("invalid_arguments","Expected a JSON array of layout names.")};request.names=names
            case "--input":
                let url=URL(fileURLWithPath:value)
                let size=(try url.resourceValues(forKeys:[.fileSizeKey])).fileSize ?? 0
                guard size>0,size<900_000 else{throw AgentFailure("invalid_arguments","Import must be a local catalog below 900 KB.")}
                request.catalog=try JSONDecoder().decode(Catalog.self,from:Data(contentsOf:url))
            case "--name": request.name=value
            case "--display": guard let id=UInt32(value),id>0 else {throw AgentFailure("invalid_arguments","Invalid display ID.")};request.display=id
            case "--space": guard let id=UInt64(value),id>0 else {throw AgentFailure("invalid_arguments","Invalid Space ID.")};request.space=id
            case "--job": guard let id=UUID(uuidString:value) else {throw AgentFailure("invalid_arguments","Invalid job ID.")};request.jobID=id
            case "--request-id": guard let id=UUID(uuidString:value) else {throw AgentFailure("invalid_arguments","Invalid request ID.")};request.id=id
            case "--instance": guard let id=UUID(uuidString:value) else {throw AgentFailure("invalid_arguments","Invalid instance ID.")};request.instanceID=id
            case "--wait-seconds": guard let n=Int(value),(1...300).contains(n) else {throw AgentFailure("invalid_arguments","Wait must be 1–300 seconds.")};wait=n
            default: throw AgentFailure("invalid_arguments","Unknown option: \(flag)")
            }
        }
        guard !(seen.contains("--wait") && seen.contains("--wait-seconds")) else {throw AgentFailure("invalid_arguments","Choose one wait option.")}
        if wait>0 && !command.modifies && command != .job && command != .cancel {throw AgentFailure("invalid_arguments","This command has no job to wait for.")}
        try request.validate();return Invocation(request:request,waitSeconds:wait,table:seen.contains("--table"))
    }
    static func exchange(_ request: AgentRequest) throws -> AgentResponse {
        let data=try JSONEncoder().encode(request)
        do {return try AgentResponse.decode(AgentSocket.exchange(data,responseTimeout:[.improvementCodexProjects,.improvementCodexChats,.improvementCodexCreateProject,.improvementCodexNewChat,.improvementConnect,.improvementSend,.improvementCreateProject].contains(request.command) ? 45 : 3))}
        catch {
            if !UserDefaults.standard.bool(forKey:"agentAccessEnabled") {throw AgentFailure("agent_disabled","Agent access is off. Enable it in Window Factory Settings → General.")}
            var info=stat()
            if lstat(AgentSocket.path,&info) != 0 {throw AgentFailure("not_running","The agent listener is unavailable. Open Window Factory normally; this CLI does not launch a second instance.")}
            throw error
        }
    }
    static func execute(_ args: [String],call: (AgentRequest) throws -> AgentResponse = AgentCLI.exchange) -> (Data,Int32) {
        var requestID: UUID?
        do {
            let invocation=try parse(args);requestID=invocation.request.id
            var response=try call(invocation.request)
            if invocation.table && response.ok {
                return (Data(try table(response.result,for:invocation.request.command).utf8),0)
            }
            if invocation.waitSeconds>0,let job=response.result?.job,!job.terminal {
                let deadline=Date().addingTimeInterval(Double(invocation.waitSeconds))
                while Date()<deadline {
                    Thread.sleep(forTimeInterval:0.1)
                    var poll=AgentRequest(command:.job);poll.jobID=job.id;poll.instanceID=response.instanceID
                    do {
                        var next=try call(poll)
                        if !next.ok {
                            next.result=response.result
                            next.error=AgentFailure(next.code,"Waiting stopped; the last known job is included. Completed changes may remain. \(next.error?.message ?? "")")
                        }
                        response=next
                    }
                    catch {
                        response.ok=false;response.code="wait_interrupted";response.error=AgentFailure("wait_interrupted","The last known job is included. It may have completed changes; reconcile it before retrying. \(error.localizedDescription)");break
                    }
                    if !response.ok || response.result?.job?.terminal==true {break}
                }
                if response.ok,response.result?.job?.terminal==false {
                    response.ok=false;response.code="wait_timeout";response.error=AgentFailure("wait_timeout","Job may still be running. Poll its job ID; do not resubmit the operation.")
                }
            }
            response.requestID=invocation.request.id
            let status=response.result?.job?.status
            let exitCode:Int32 = !response.ok || ["failed","partial","cancelled"].contains(status ?? "") ? 1 : 0
            return (response.encoded(),exitCode)
        } catch {return (AgentResponse.failure(error,id:requestID).encoded(),2)}
    }
    static func run(_ args: [String]) -> Never {
        if let text=helpText(args) {print(text);exit(0)}
        let (data,status)=execute(args);FileHandle.standardOutput.write(data);FileHandle.standardOutput.write(Data([10]));exit(status)
    }
}
