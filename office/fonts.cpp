// Lists the fonts on this Mac for the converter. The class is declared here as ONLYOFFICE core declares it (ApplicationFontsWorker.h).
// Usage: fonts <folder of extra fonts> <output folder>
#include <string>
#include <vector>
#include <clocale>
#include <cstdlib>
namespace NSFonts { class IApplicationFonts; }
class CApplicationFontsWorkerBreaker; class CApplicationFontsWorker_private;
class CApplicationFontsWorker { public:
  bool m_bIsUseSystemFonts, m_bIsUseSystemUserFonts; std::vector<std::wstring> m_arAdditionalFolders; std::wstring m_sDirectory;
  bool m_bIsUseOpenType, m_bIsUseAllVersions, m_bIsNeedThumbnails, m_bIsRemoveOldThumbnails, m_bSeparateThumbnails; std::vector<double> m_arThumbnailsScales; bool m_bIsGenerateThumbnailsEA;
  std::wstring m_sThumbnailsDirectory, m_sAllFontsJSPath, m_sWebAllFontsJSPath, m_sWebFontsDirectory; bool m_bIsCleanDirectory;
private: CApplicationFontsWorker_private* m_pInternal;
public: CApplicationFontsWorker(); ~CApplicationFontsWorker(); NSFonts::IApplicationFonts* Check(); };
static std::wstring w(const char* s) { std::wstring r; size_t n = mbstowcs(nullptr, s, 0); r.resize(n); mbstowcs(&r[0], s, n); return r; }
int main(int c, char** v) { if (c < 3) return 2; setlocale(LC_ALL, "en_US.UTF-8");
  CApplicationFontsWorker f; f.m_bIsUseSystemFonts = true; f.m_bIsUseSystemUserFonts = true; f.m_arAdditionalFolders.push_back(w(v[1])); f.m_sDirectory = w(v[2]);
  f.m_bIsUseOpenType = true; f.m_bIsUseAllVersions = false; f.m_bIsNeedThumbnails = false; f.m_sAllFontsJSPath = w(v[2]) + L"/AllFonts.js"; f.m_bIsCleanDirectory = false;
  return f.Check() ? 0 : 1; }
