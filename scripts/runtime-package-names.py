"""Apply the installed HomeLibre names to files from component packages."""


def canonical_runtime_name(name):
    root_names = {
        'HomeLibRuUpdater.exe': 'HomeLibreUpdater.exe',
        'HomeLibReader.exe': 'HomeLibreReader.exe',
        'HomeLibReader-LICENSE.txt': 'HomeLibreReader-LICENSE.txt',
    }
    if name in root_names:
        return root_names[name]
    return '/'.join(
        'HomeLibre' + part[len('HomeLib'):]
        if part.startswith('HomeLib') and not part.startswith('HomeLibre') else part
        for part in name.split('/')
    )


def canonical_runtime_content(name, data):
    if name.startswith('tools/djvu/HomeLibreDjvu-source/') and name.endswith(('.dpr', '.dproj', '.md')):
        return data.replace(b'HomeLibDjvu', b'HomeLibreDjvu')
    return data
