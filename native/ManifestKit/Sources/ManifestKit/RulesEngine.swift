import Foundation
import JavaScriptCore

public enum RulesFailure: Error, Equatable {
    case bundleUnreadable(String)
    case bundleDidNotLoad(String)
    case unknownFunction(String)
    case threw(String)
}

/// The synchronous core: the bundled web rules (Sources/ManifestKit/rules.js) in one JSContext.
/// Not thread-safe. RulesEngine wraps it in an actor; LedgerStore.load uses it
/// directly because load is synchronous (rules-run-in-javascriptcore).
final class RulesCore {
    typealias Failure = RulesFailure

    private let context: JSContext
    private let invoke: JSValue
    private let read: JSValue
    private let mapped: JSValue

    init(bundleURL: URL) throws {
        guard let source = try? String(contentsOf: bundleURL, encoding: .utf8) else {
            throw Failure.bundleUnreadable(bundleURL.path)
        }
        guard let ctx = JSContext() else { throw Failure.bundleDidNotLoad("no JSContext") }
        var thrown: String?
        ctx.exceptionHandler = { _, e in thrown = e?.toString() }
        ctx.evaluateScript(source)
        // One trampoline: name and args JSON in, result JSON out. "null" stands for undefined.
        // {"$set": [...]} in the args becomes a Set, because JSON has none (filterTally's sticky), and {"$has": [...]}
        // a function that says whether it was given that value (undoEntry's hasPhoto).
        // `map` calls the rule once for each entry of a list, with the other arguments parsed once.
        let glue = """
        (function () {
          function revive(k, v) {
            if (!v || Array.isArray(v) || typeof v !== "object") return v;
            if (Array.isArray(v.$set)) return new Set(v.$set);
            if (Array.isArray(v.$has)) { var s = new Set(v.$has); return function (x) { return s.has(x); }; }
            return v;
          }
          function rule(name) {
            var f = Rules[name];
            if (typeof f !== "function") throw new Error("unknown function: " + name);
            return f;
          }
          return {
            call: function (name, argsJSON) {
              var out = JSON.stringify(rule(name).apply(null, JSON.parse(argsJSON, revive)));
              return out === undefined ? "null" : out;
            },
            map: function (name, listJSON, restJSON) {
              var f = rule(name), rest = JSON.parse(restJSON, revive);
              return JSON.stringify(JSON.parse(listJSON).map(function (x) {
                var out = f.apply(null, [x].concat(rest));
                return out === undefined ? null : out;
              }));
            }
          };
        })()
        """
        // A constant such as SYNC_TIMEOUT_MS is not a function, so `call` refuses it.
        let readGlue = "(function (name) { return JSON.stringify(Rules[name]); })"
        guard thrown == nil, let trampoline = ctx.evaluateScript(glue), let rd = ctx.evaluateScript(readGlue), thrown == nil,
              let fn = trampoline.forProperty("call"), let each = trampoline.forProperty("map") else {
            throw Failure.bundleDidNotLoad(thrown ?? "unknown")
        }
        ctx.exceptionHandler = nil
        context = ctx
        invoke = fn
        read = rd
        mapped = each
    }

    /// `Rules[name]` as JSON, for a constant.
    func constant(_ name: String) throws -> String {
        guard let s = read.call(withArguments: [name])?.toString(), s != "undefined" else {
            throw Failure.unknownFunction(name)
        }
        return s
    }

    /// Calls `Rules[name](...JSON.parse(argsJSON))` and returns the result as JSON.
    func call(_ name: String, _ argsJSON: String) throws -> String {
        try run(invoke, name, [name, argsJSON])
    }

    /// `Rules[name](x, ...JSON.parse(restJSON))` for each x of the list, as a JSON list.
    func map(_ name: String, _ listJSON: String, _ restJSON: String) throws -> String {
        try run(mapped, name, [name, listJSON, restJSON])
    }

    private func run(_ function: JSValue, _ name: String, _ arguments: [String]) throws -> String {
        var thrown: String?
        context.exceptionHandler = { _, e in thrown = e?.toString() }
        defer { context.exceptionHandler = nil }
        let out = function.call(withArguments: arguments)
        if let thrown {
            throw thrown.hasPrefix("Error: unknown function")
                ? Failure.unknownFunction(name) : Failure.threw(thrown)
        }
        guard let s = out?.toString() else { throw Failure.threw("no result") }
        return s
    }
}

/// Runs the bundled web rules in JavaScriptCore.
/// Data crosses as JSON strings. The context lives inside the actor, so it is
/// only ever touched from one place (rules-run-in-javascriptcore).
public actor RulesEngine {
    public typealias Failure = RulesFailure

    private let core: RulesCore

    public init(bundleURL: URL) throws { core = try RulesCore(bundleURL: bundleURL) }

    /// Calls `Rules[name](...JSON.parse(argsJSON))` and returns the result as JSON.
    public func call(_ name: String, _ argsJSON: String) throws -> String {
        try core.call(name, argsJSON)
    }

    /// `Rules[name](x, ...JSON.parse(restJSON))` for each x of the list, as a JSON list.
    public func map(_ name: String, _ listJSON: String, _ restJSON: String) throws -> String {
        try core.map(name, listJSON, restJSON)
    }

    /// Several calls in one actor hop. Each result stands alone: one failing call does not stop the rest.
    public func calls(_ list: [(name: String, args: String)]) -> [Result<String, Error>] {
        list.map { c in Result { try core.call(c.name, c.args) } }
    }

    /// `Rules[name]` as JSON, for a constant such as SYNC_TIMEOUT_MS.
    public func constant(_ name: String) throws -> String { try core.constant(name) }
}
