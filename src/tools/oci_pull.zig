const std = @import("std");
const zabt = @import("zabt");
const options = @import("oci_options.zig");
const output = @import("oci_output.zig");
const runtime_mod = @import("oci_runtime.zig");

pub const usage =
    "Usage: zabt oci pull REF [-o FILE] [options]\n" ++
    "\n" ++
    "Pull one supported direct Wasm artifact from a registry or OCI layout.\n" ++
    "Without -o, an artifact from a registry is saved in the current directory\n" ++
    "as the last part of its repository plus .wasm, and that name is printed.\n" ++
    "The output is atomically published and is not overwritten unless --force\n" ++
    "is specified. OCI layer titles are never used as paths.\n" ++
    "\n" ++
    "Options:\n" ++
    "  -o, --output FILE                 Output filename (required for a layout)\n" ++
    "  --force                           Atomically replace one regular file\n" ++
    "  --json                            Emit the versioned JSON result\n" ++
    options.endpoint_help;

pub const Options = struct {
    reference_text: []const u8,
    reference: zabt.oci.Reference,
    /// Null to name the file after the repository.
    output_file: ?[]const u8,
    force: bool = false,
    json: bool = false,
    endpoint: ?options.EndpointOptions,
};

pub const Error = options.Error || zabt.oci.reference.Error ||
    output.ExecutionError || error{
    MissingReference,
    LayoutRequiresOutput,
    ReservedOutputName,
    UnexpectedArgument,
};

pub fn parseArgs(args: []const []const u8) Error!Options {
    var endpoint_builder: options.EndpointBuilder = .{};
    var reference_text: ?[]const u8 = null;
    var output_file: ?[]const u8 = null;
    var force = false;
    var json = false;
    var output_seen = false;
    var force_seen = false;
    var json_seen = false;

    var index: usize = 0;
    while (index < args.len) : (index += 1) {
        const arg = args[index];
        if (try endpoint_builder.consume(args, &index, .single)) continue;
        if (std.mem.eql(u8, arg, "-o") or
            std.mem.eql(u8, arg, "--output"))
        {
            try options.markOnce(&output_seen);
            output_file = try options.takeValue(args, &index);
            try options.validateOutputFile(output_file.?);
        } else if (std.mem.eql(u8, arg, "--force")) {
            try options.markOnce(&force_seen);
            force = true;
        } else if (std.mem.eql(u8, arg, "--json")) {
            try options.markOnce(&json_seen);
            json = true;
        } else if (std.mem.startsWith(u8, arg, "-")) {
            return if (options.isPlaintextSecretOption(arg))
                error.PlaintextSecretOption
            else
                error.UnknownOption;
        } else if (reference_text == null) {
            reference_text = arg;
        } else {
            return error.UnexpectedArgument;
        }
    }

    const requested = reference_text orelse return error.MissingReference;
    const parsed = try zabt.oci.parseReference(requested, .source);
    if (output_file == null) switch (parsed) {
        .layout => return error.LayoutRequiresOutput,
        .registry => |registry| if (isReservedOnWindows(
            std.fs.path.basenamePosix(registry.repository),
        )) return error.ReservedOutputName,
    };
    return .{
        .reference_text = requested,
        .reference = parsed,
        .output_file = output_file,
        .force = force,
        .json = json,
        .endpoint = try endpoint_builder.finish(parsed),
    };
}

/// The last part of a repository, with `.wasm` unless it already ends in it.
/// Repository parts can't hold `..` or a backslash, so this names a file in
/// the current directory.
fn defaultOutputFileAlloc(
    allocator: std.mem.Allocator,
    repository: []const u8,
) error{OutOfMemory}![]u8 {
    const name = std.fs.path.basenamePosix(repository);
    const extension = if (std.mem.endsWith(u8, name, ".wasm")) "" else ".wasm";
    return std.mem.concat(allocator, u8, &.{ name, extension });
}

/// Windows opens a device for these names, whatever extension follows.
fn isReservedOnWindows(name: []const u8) bool {
    const stem = name[0 .. std.mem.indexOfScalar(u8, name, '.') orelse name.len];
    for ([_][]const u8{ "con", "prn", "aux", "nul" }) |device| {
        if (std.mem.eql(u8, stem, device)) return true;
    }
    return stem.len == 4 and stem[3] >= '1' and stem[3] <= '9' and
        (std.mem.startsWith(u8, stem, "com") or
            std.mem.startsWith(u8, stem, "lpt"));
}

pub fn execute(
    args: []const []const u8,
    runtime: *runtime_mod.Runtime,
) Error!void {
    const parsed = try parseArgs(args);
    var default_output_file: ?[]u8 = null;
    defer if (default_output_file) |value| runtime.allocator.free(value);
    const output_file = parsed.output_file orelse blk: {
        default_output_file = try defaultOutputFileAlloc(
            runtime.allocator,
            parsed.reference.registry.repository,
        );
        break :blk default_output_file.?;
    };
    const extraction_options: zabt.oci.ExtractionOptions = .{
        .force = parsed.force,
    };
    zabt.oci.preflightExtractionOutput(
        runtime.io,
        output_file,
        extraction_options,
    ) catch |err| return output.mapLocalWriteError(err);

    switch (parsed.reference) {
        .registry => |reference| {
            var source = runtime.openRegistrySource(
                reference,
                parsed.endpoint.?,
            ) catch |err| return output.mapExecutionError(err);
            defer source.deinit();
            var resolved = source.resolve(reference) catch |err|
                return output.mapExecutionError(err);
            defer resolved.deinit();
            var immutable_source = source.resolvedSource(&resolved);
            try pullResolved(
                runtime,
                parsed,
                output_file,
                resolved.canonical_reference,
                immutable_source.asTransport(),
                resolved.descriptor,
                resolved.bytes,
                extraction_options,
            );
        },
        .layout => |reference| {
            var source = zabt.oci.LayoutSource.init(
                runtime.io,
                runtime.allocator,
                reference.path,
            );
            var resolved = source.resolve(reference) catch |err|
                return output.mapExecutionError(err);
            defer resolved.deinit();
            const canonical = std.fmt.allocPrint(
                runtime.allocator,
                "oci:{s}@{s}",
                .{ reference.path, resolved.descriptor.digest },
            ) catch return error.OutOfMemory;
            defer runtime.allocator.free(canonical);
            try pullResolved(
                runtime,
                parsed,
                output_file,
                canonical,
                source.asTransport(),
                resolved.descriptor,
                resolved.bytes,
                extraction_options,
            );
        },
    }
}

fn pullResolved(
    runtime: *runtime_mod.Runtime,
    parsed: Options,
    output_file: []const u8,
    canonical: []const u8,
    source: zabt.oci.Source,
    root_descriptor: zabt.oci.Descriptor,
    manifest_bytes: []const u8,
    extraction_options: zabt.oci.ExtractionOptions,
) output.ExecutionError!void {
    var document = zabt.oci.parseDocument(
        runtime.allocator,
        manifest_bytes,
    ) catch |err| return output.mapExecutionError(err);
    defer document.deinit();
    const manifest = switch (document.value) {
        .index => return error.UnsupportedContent,
        .manifest => |manifest| manifest.value,
    };

    const result = zabt.oci.extractResolvedSource(
        runtime.io,
        runtime.allocator,
        source,
        root_descriptor,
        manifest_bytes,
        output_file,
        extraction_options,
    ) catch |err| return output.mapLocalWriteError(err);
    if (manifest.layers.len != 1) return error.UnsupportedContent;
    const payload = manifest.layers[0];

    if (parsed.json) {
        output.writeJson(runtime, output.PullV1{
            .originalReference = parsed.reference_text,
            .reference = canonical,
            .root = output.descriptor(root_descriptor),
            .manifest = output.descriptor(root_descriptor),
            .config = output.descriptor(manifest.config),
            .payload = output.descriptor(payload),
            .profile = output.profileText(result.profile),
            .output = output_file,
            .size = result.bytes_written,
        }) catch return error.CommittedButReportingFailed;
    } else if (parsed.output_file == null) {
        const line = std.fmt.allocPrint(
            runtime.allocator,
            "{s}\n",
            .{output_file},
        ) catch return error.CommittedButReportingFailed;
        defer runtime.allocator.free(line);
        output.writeText(runtime, line) catch
            return error.CommittedButReportingFailed;
    }
}

const digest =
    "sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";

test "pull parses registry or layout and exactly one output filename" {
    const tagged = try parseArgs(&.{
        "registry.example/team/app:tag",
        "-o",
        "app.wasm",
    });
    try std.testing.expect(tagged.reference == .registry);
    try std.testing.expectEqualStrings("app.wasm", tagged.output_file.?);
    try std.testing.expect(!tagged.force);

    const immutable = try parseArgs(&.{
        "registry.example/team/app@" ++ digest,
        "--output",
        "out/app.wasm",
        "--force",
        "--json",
        "--no-credential-discovery",
    });
    try std.testing.expect(immutable.force);
    try std.testing.expect(immutable.json);
    try std.testing.expect(immutable.endpoint.?.credentials == .none);

    const layout = try parseArgs(&.{ "oci:layout", "-o", "app.wasm" });
    try std.testing.expect(layout.reference == .layout);
    try std.testing.expect(layout.endpoint == null);
}

test "pull names the file after the repository without -o" {
    const cases = [_]struct { []const u8, []const u8 }{
        .{ "ghcr.io/wazig-dev/visuals-python:0.1.1", "visuals-python.wasm" },
        .{ "registry.example/team/echo@" ++ digest, "echo.wasm" },
        .{ "registry.example/app:tag", "app.wasm" },
        .{ "registry.example/team/echo.wasm:v1", "echo.wasm" },
        .{ "registry.example/nul/com10:v1", "com10.wasm" },
    };
    for (cases) |case| {
        const reference_text, const expected = case;
        const parsed = try parseArgs(&.{reference_text});
        try std.testing.expect(parsed.output_file == null);
        const actual = try defaultOutputFileAlloc(
            std.testing.allocator,
            parsed.reference.registry.repository,
        );
        defer std.testing.allocator.free(actual);
        try std.testing.expectEqualStrings(expected, actual);
    }

    for ([_][]const u8{
        "registry.example/team/nul:v1",
        "registry.example/team/aux.v2:v1",
        "registry.example/team/com1.wasm:v1",
    }) |reserved| {
        try std.testing.expectError(
            error.ReservedOutputName,
            parseArgs(&.{reserved}),
        );
        _ = try parseArgs(&.{ reserved, "-o", "app.wasm" });
    }
}

test "pull rejects missing duplicate directory-like and extra outputs" {
    try std.testing.expectError(
        error.MissingSelection,
        parseArgs(&.{ "registry.example/team/app", "-o", "app.wasm" }),
    );
    try std.testing.expectError(
        error.LayoutRequiresOutput,
        parseArgs(&.{"oci:layout"}),
    );
    try std.testing.expectError(
        error.DuplicateOption,
        parseArgs(&.{
            "registry.example/team/app:tag", "-o", "a", "--output", "b",
        }),
    );
    try std.testing.expectError(
        error.InvalidOutputFile,
        parseArgs(&.{ "registry.example/team/app:tag", "-o", "out/" }),
    );
    try std.testing.expectError(
        error.RegistryOptionForLayout,
        parseArgs(&.{ "oci:layout", "-o", "app.wasm", "--token-stdin" }),
    );
    try std.testing.expectError(
        error.UnexpectedArgument,
        parseArgs(&.{
            "registry.example/team/app:tag", "-o", "app.wasm", "extra",
        }),
    );
}
