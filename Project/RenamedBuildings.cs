using System;
using System.Collections.Generic;

namespace Personify.Project
{
    /// <summary>
    /// Buildings that carry another name since game 0.4.8. Personnel maps the same pairs when it builds a schedule, so
    /// a pack that names a building the way the other game version does still works and needs no warning.
    /// </summary>
    public static class RenamedBuildings
    {
        private static readonly (string Old, string New)[] Pairs =
        {
            ("Cafe", "The Butter Box"),
            ("Chemical Plant A", "Koyama Chemical Company"),
            ("Boutique Store", "Bleuball's Boutique"),
        };

        /// <summary>The name <paramref name="exists"/> knows the building by: the name itself, else its name in the
        /// other game version, else null.</summary>
        public static string Find(string name, Func<string, bool> exists)
        {
            if (string.IsNullOrWhiteSpace(name)) return null;
            string wanted = name.Trim();
            if (exists(wanted)) return wanted;
            foreach (var (old, renamed) in Pairs)
            {
                string other = string.Equals(wanted, old, StringComparison.OrdinalIgnoreCase) ? renamed
                    : string.Equals(wanted, renamed, StringComparison.OrdinalIgnoreCase) ? old : null;
                if (other != null) return exists(other) ? other : null;
            }
            return null;
        }

        /// <summary>Lowercased name from the other game version -> name in the captured world, for every renamed
        /// building the world has.</summary>
        public static Dictionary<string, string> InWorld(ICollection<string> buildings)
        {
            var map = new Dictionary<string, string>();
            foreach (var (old, renamed) in Pairs)
            {
                if (buildings.Contains(renamed) && !buildings.Contains(old)) map[old.ToLowerInvariant()] = renamed;
                else if (buildings.Contains(old) && !buildings.Contains(renamed)) map[renamed.ToLowerInvariant()] = old;
            }
            return map;
        }
    }
}
