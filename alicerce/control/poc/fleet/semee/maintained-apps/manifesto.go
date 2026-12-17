// Package maintained_apps: substituto da Beta. Só o formato JSON público do manifesto de apps mantidos
// pelo Fleet (recurso Premium), para o sync MIT compilar.
package maintained_apps

import "strings"

type FMAQueries struct {
	Exists  string `json:"exists"`
	Patched string `json:"patched"`
	Open    string `json:"open"`
}

type FMAManifestApp struct {
	Version            string     `json:"version"`
	Queries            FMAQueries `json:"queries"`
	InstallerURL       string     `json:"installer_url"`
	InstallScriptRef   string     `json:"install_script_ref"`
	UninstallScriptRef string     `json:"uninstall_script_ref"`
	SHA256             string     `json:"sha256"`
	Slug               string     `json:"-"`
	DefaultCategories  []string   `json:"default_categories"`
	UpgradeCode        string     `json:"upgrade_code,omitempty"`
}

type FMAManifestFile struct {
	Versions []*FMAManifestApp `json:"versions"`
	Refs     map[string]string `json:"refs"`
}

// Platform é a segunda parte do slug "app/plataforma".
func (a *FMAManifestApp) Platform() string {
	if i := strings.IndexByte(a.Slug, '/'); i >= 0 && strings.Count(a.Slug, "/") == 1 {
		return a.Slug[i+1:]
	}
	return ""
}
