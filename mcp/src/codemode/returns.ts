// What each function resolves to. Written by hand because the app decides it;
// a test keeps one entry per function. A refusal is never here: it throws.
export const RETURNS: Record<string, string> = {
  get_state: `{
  screens: {index: number, frame: Frame, visible: Frame}[], // points, origin top-left of the primary
  windows: {app: string, title: string, screen: number, window_index: number, minimized: boolean, pid: number,
    bundle_id?: string, bundle_path?: string, frame: Frame /* points */, fraction?: Frame /* 0..1 of the screen */}[],
  zone_sets: Record<string, (Frame & {name?: string})[]>, screen_zone_sets: Record<string /* screen index */, string>,
  zone_gap: number, zone_set_gaps: Record<string, number>,
  workspaces: Record<string, {apps: string[], move_existing: boolean, items: WorkspaceItem[] /* the shape save_workspace takes */}>,
  app_rules: {app: string, zone: number, screen?: number, screen_uuid?: string}[],
  awake: boolean, awake_details: {requested: boolean, status: string, available: boolean, available_now: boolean, session_ends: string /* "" when open-ended */,
    bound_pid: number, power: "ac" | "battery", allow_on_battery: boolean, auto_while_charging: boolean, apps_enabled: boolean, apps: string[],
    schedule: {enabled: boolean, from: string, to: string, days: number[] /* Sunday is 1 */}},
  agents: {name: string, version: string, online: boolean, selected: boolean}[], selected_agent?: string, agent_exclusive: boolean,
  accessibility_granted: boolean, disabled_features: string[], excluded_apps: string[], text_languages: string[],
  place_new_windows: boolean, auto_fill_zones: boolean,
  update?: {installed: string, latest?: string, available: boolean, phase: string, status: string, automatic: boolean, notes?: string, page?: string},
  rev: number
}`,
  save_workspace: "{ok: true, saved: string, items: number, apps: string[]}",
  launch_workspace: "{ok: boolean, workspace: string, results: {ok: boolean, app?: string, skipped?: string, error?: string}[]}",
  delete_workspace: "{ok: true, deleted: string}",
  apply_layout: "{results: {ok: boolean, app?: string, error?: string}[], accessibility_granted: boolean}",
  snap_window: "{ok: true, app: string, screen: number, zone: number, zones: number, name?: string}",
  save_zone_set: "{ok: true, saved: string, zones: number, gap: number | null}",
  assign_zone_set: "{ok: true}",
  delete_zone_set: "{ok: true, deleted: string}",
  set_app_rule: "{ok: true, rule: {app: string, zone: number, screen?: number, screen_uuid?: string}, rules: number}",
  clear_app_rule: "{ok: true, deleted: string}",
  set_awake: "{ok: true, awake: boolean, available: boolean, status: string}",
  take_screenshot: "{ok: true, path?: string, preview_path?: string, clipboard?: true, editor_open?: true, note?: string, warning?: string}",
  annotate_screenshot: "{ok: true, path: string, preview_path?: string, marks: number, clipboard?: true, note?: string, warning?: string}",
  extract_text: "{ok: true, text: string, lines: {text: string, confidence: number, box: Frame}[], clipboard?: true, note?: string}",
  measure_screen:
    "{ok: true, kind: string, screen: number, points: Frame, pixels: {w: number, h: number}, fraction?: Frame, scale: number, text: string, distance?: number, distance_pixels?: number, from?: Point, to?: Point}",
  select_agent: "{ok: true, selected_agent?: string, exclusive?: boolean}",
  check_for_update:
    "{ok: true, checking: true, installed: string, latest?: string, available: boolean, phase: string, status: string, automatic: boolean, notes?: string, page?: string}",
};
