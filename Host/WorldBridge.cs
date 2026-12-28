using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using Newtonsoft.Json.Linq;
using Personify.Editor.World;
using UnityEngine;

namespace Personify.Host
{
    /// <summary>The map, places and NPC catalog for the Routine and Relations areas.</summary>
    internal static class WorldBridge
    {
        internal const string MapImage = "personify-map";
        private static bool _mapSent;

        internal static void Reset() { _mapSent = false; _town = null; }

        internal static JObject Catalog()
        {
            var w = WorldData.Current;
            var npcs = GameData.Npcs();
            return new JObject
            {
                ["hasWorld"] = w != null,
                ["hasNpcs"] = npcs != null,
                ["buildings"] = new JArray((w?.Places.Where(p => p.Kind == "building" && !p.NoDoor).Select(p => p.Name).Distinct().OrderBy(n => n) ?? Enumerable.Empty<string>()).ToArray<object>()),
                ["renamedBuildings"] = JObject.FromObject(Personify.Project.RenamedBuildings.InWorld(
                    new HashSet<string>(w?.Places.Where(p => p.Kind == "building").Select(p => p.Name) ?? Enumerable.Empty<string>(), StringComparer.OrdinalIgnoreCase))),
                ["regions"] = new JArray((w?.RegionNames ?? new System.Collections.Generic.List<string>()).ToArray<object>()),
                ["npcs"] = new JArray((npcs ?? new System.Collections.Generic.List<GameData.CatalogNpc>()).Select(n => new JObject
                {
                    ["id"] = n.id, ["name"] = n.name, ["region"] = n.region, ["role"] = n.role, ["source"] = n.source,
                })),
                ["items"] = GameData.Items(),
            };
        }

        /// <summary>Buildings a stay-in-building step cannot enter, for the problem list.</summary>
        internal static HashSet<string> DoorlessBuildings()
        {
            var w = WorldData.Current;
            return w == null ? null : new HashSet<string>(w.Places.Where(p => p.Kind == "building" && p.NoDoor).Select(p => p.Name), StringComparer.OrdinalIgnoreCase);
        }

        /// <summary>Seat sets and buildings of the captured world for the problem list; null when no world was captured yet.
        /// The buildings the capture leaves out on purpose still exist in the game, so they count as found.</summary>
        internal static Personify.Project.WorldRefs Refs()
        {
            var w = WorldData.Current;
            if (w == null) return null;
            return new Personify.Project.WorldRefs(
                w.Places.Where(p => p.Kind == "seat").Select(p => string.IsNullOrEmpty(p.Path) ? p.Name : p.Path),
                w.Places.Where(p => p.Kind == "building").Select(p => p.Name).Concat(Personify.Editor.World.WorldCapture.HiddenBuildingNames));
        }

        internal static JObject Map()
        {
            var w = WorldData.Current;
            if (w == null) return new JObject { ["hasMap"] = false };
            if (!_mapSent)
            {
                string file = Path.Combine(WorldData.Dir, "map.png");
                if (File.Exists(file))
                {
                    try
                    {
                        EditorHost.PublishImage(MapImage, File.ReadAllBytes(file));
                        _mapSent = true;
                        Core.Log.Msg($"[world] map picture sent to the page ({file}).");
                    }
                    catch (Exception e) { Core.Log.Error($"[world] reading the map picture {file} failed: {e.Message}"); }
                }
                else Core.Log.Warning($"[world] no map picture at {file} - the map stays empty until a save is loaded.");
            }
            return new JObject
            {
                ["hasMap"] = _mapSent,
                ["image"] = "s1://" + MapImage,
                ["minX"] = w.MinX, ["minZ"] = w.MinZ, ["maxX"] = w.MaxX, ["maxZ"] = w.MaxZ,
                ["places"] = new JArray(w.Places.Where(p => !p.NoDoor).Select(p => new JObject
                {
                    ["kind"] = p.Kind == "parking" ? "carpark" : p.Kind, ["name"] = string.IsNullOrEmpty(p.Path) ? p.Name : p.Path, ["label"] = p.Label,
                    ["x"] = Math.Round(p.X, 2), ["y"] = Math.Round(p.Y, 2), ["z"] = Math.Round(p.Z, 2),
                })),
                ["vehicles"] = new JArray(w.Vehicles.Select(v => new JObject { ["code"] = v.Code, ["label"] = v.Label })),
            };
        }

        private static JObject _town;
        private static DateTime _townStamp;

        /// <summary>
        /// Every town NPC with home, map point, connections and mugshot from the last loaded save, for the Relations
        /// map. Mugshots reach the page as s1://town-&lt;stamp&gt;-&lt;id&gt;; the stamp changes with each capture.
        /// </summary>
        internal static JObject Town()
        {
            if (!File.Exists(TownData.File)) return new JObject { ["hasTown"] = false };
            DateTime stamp;
            try { stamp = File.GetLastWriteTimeUtc(TownData.File); }
            catch (Exception e) { Core.Log.Error("[town] reading the time of " + TownData.File + " failed: " + e.Message); return new JObject { ["hasTown"] = false }; }
            if (_town != null && stamp == _townStamp) return _town;

            var t = TownData.Load();
            if (t == null) return new JObject { ["hasTown"] = false };
            string tag = stamp.Ticks.ToString("x");
            int sent = 0, missing = 0;
            var list = new JArray();
            foreach (var n in t.Npcs)
            {
                string face = null;
                if (!string.IsNullOrEmpty(n.Face))
                {
                    string file = Path.Combine(TownData.FacesDir, n.Face);
                    try
                    {
                        if (File.Exists(file))
                        {
                            string name = "town-" + tag + "-" + n.Id;
                            EditorHost.PublishImage(name, File.ReadAllBytes(file));
                            face = "s1://" + name;
                            sent++;
                        }
                        else missing++;
                    }
                    catch (Exception e) { missing++; Core.Log.Warning($"[town] mugshot {file} could not be read: {e.Message}"); }
                }
                var o = new JObject
                {
                    ["id"] = n.Id, ["name"] = n.Name, ["region"] = n.Region,
                    ["x"] = n.X, ["z"] = n.Z, ["conns"] = new JArray(n.Connections.ToArray<object>()),
                };
                if (n.Home != null) o["home"] = n.Home;
                if (face != null) o["face"] = face;
                list.Add(o);
            }
            _town = new JObject { ["hasTown"] = true, ["capturedUtc"] = t.CapturedUtc, ["npcs"] = list };
            _townStamp = stamp;
            Core.Log.Msg($"[town] {t.Npcs.Count} town NPC(s) sent to the page, {sent} mugshot(s), {missing} missing.");
            return _town;
        }

        internal static JObject Ground(JObject a)
        {
            var w = WorldData.Current;
            if (w == null) return Calls.Fail("no_world");
            float x = (float?)a["x"] ?? 0f, z = (float?)a["z"] ?? 0f;
            Vector3 p = w.SnapToGround(new Vector3(x, 0f, z), out bool snapped);
            return new JObject
            {
                ["ok"] = true,
                ["x"] = Math.Round(p.x, 2), ["y"] = Math.Round(p.y, 2), ["z"] = Math.Round(p.z, 2),
                ["region"] = w.RegionAt(p) ?? "",
                ["walkable"] = snapped,
            };
        }
    }
}
