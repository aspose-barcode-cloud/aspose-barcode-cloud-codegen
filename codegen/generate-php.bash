#!/bin/bash
set -euo pipefail

specSource="../spec/aspose-barcode-cloud.json"
tempDir=".generated/php"
targetDir="../submodules/php"

if [ -d "${tempDir}" ];
then
     rm -rf "${tempDir}"
fi

# java -jar Tools/openapi-generator-cli.jar config-help -g php ; exit 1
# java -DdebugModels -jar Tools/openapi-generator-cli.jar generate -i "${specSource}" -g php -t Templates/php -o "${tempDir}" -c config-php.json > debugModels.php.json; exit
# java -DdebugOperations -jar Tools/openapi-generator-cli.jar generate -i "${specSource}" -g php -t Templates/php -o "${tempDir}" -c config-php.json > debugOperations.php.json; exit
java -jar Tools/openapi-generator-cli.jar generate -i "${specSource}" -g php -t Templates/php -o "${tempDir}" -c config-php.json

# Restore namespaces flattened by generator 7.22.0 when a $ref has sibling keywords
# (description, default) or is the only entry of an allOf: it emits
# \AsposeBarCodeModelGenerateParams instead of \Aspose\BarCode\Model\GenerateParams,
# in the models and in the docs. Model docs link a type by its file name, so the
# link target (\AsposeBarCodeModelGenerateParams.md) becomes (GenerateParams.md).
# API docs link an enum parameter by its full type name, so the link target
# (../Model/\Aspose\BarCode\Model\EncodeBarcodeType.md) becomes (../Model/EncodeBarcodeType.md).
for file in "${tempDir}/lib/Model/"*.php "${tempDir}/docs/Api/"*.md "${tempDir}/docs/Model/"*.md; do
    sed -e 's|(\\AsposeBarCodeModel\([A-Za-z0-9_]*\.md)\)|(\1|g' \
        -e 's|\\AsposeBarCodeModel|\\Aspose\\BarCode\\Model\\|g' \
        -e 's|(\.\./Model/\\Aspose\\BarCode\\Model\\\([A-Za-z0-9_]*\.md)\)|(../Model/\1|g' "${file}" > "${file}.tmp"
    mv "${file}.tmp" "${file}"
done

python Tools/split-php-file.py "${tempDir}/lib/Api/GenerateApi.php" "${tempDir}/lib/Requests/"
python Tools/split-php-file.py "${tempDir}/lib/Api/ScanApi.php" "${tempDir}/lib/Requests/"
python Tools/split-php-file.py "${tempDir}/lib/Api/RecognizeApi.php" "${tempDir}/lib/Requests/"
# python Tools/split-php-file.py "${tempDir}/lib/Api/StorageApi.php" "${tempDir}/lib/Requests/"

rm -f "${targetDir}/src/Aspose/BarCode/"*Api.php
mv "${tempDir}/lib/Api/"* "${targetDir}/src/Aspose/BarCode"
# Drop FormDataProcessor.php (new in 7.22.0, unreferenced by the rest of the SDK)
rm -f "${tempDir}/lib/FormDataProcessor.php"
mv "${tempDir}/lib/"*.php "${targetDir}/src/Aspose/BarCode"

rm -f "${targetDir}/src/Aspose/BarCode/Model/"*
# Drop ModelInterface.php: an orphan swagger-codegen interface that no generated model
# implements (models declare only ArrayAccess). Unused; keeping it ships dead surface.
rm -f "${tempDir}/lib/Model/ModelInterface.php"
mv "${tempDir}/lib/Model/"* "${targetDir}/src/Aspose/BarCode/Model"

rm -f "${targetDir}/src/Aspose/BarCode/Requests/"*
mv "${tempDir}/lib/Requests/"* "${targetDir}/src/Aspose/BarCode/Requests/"

rm -rf "${targetDir}/docs/"*
mv "${tempDir}/docs/"* "${targetDir}/docs"

# Collapse the doubled namespace prefix introduced by openapi-generator 7.9.0+
# (see PR #19567). The remaining single namespace is valid PHP / valid Markdown
# everywhere it appears, just more verbose than what 7.8.0 emitted.
sed -i 's|\\Aspose\\BarCode\\Model\\\\Aspose\\BarCode\\Model\\|\\Aspose\\BarCode\\Model\\|g' "${targetDir}/docs/Api/"*.md

mv "${tempDir}/README.md" "${targetDir}/README.template"
../scripts/copy-common-files.bash "${targetDir}"


rm -rf "${tempDir}"

pushd "${targetDir}" && PHP_CS_FIXER_IGNORE_ENV=1 make after-gen && popd >/dev/null
