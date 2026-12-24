include("/home/awkward/Projects/fed/build/.qt/QtDeploySupport.cmake")
include("${CMAKE_CURRENT_LIST_DIR}/FastEditor-plugins.cmake" OPTIONAL)
set(__QT_DEPLOY_I18N_CATALOGS "qtbase;qtdeclarative")

qt6_deploy_qml_imports(TARGET FastEditor PLUGINS_FOUND plugins_found)
qt6_deploy_runtime_dependencies(
    EXECUTABLE "/home/awkward/Projects/fed/build/bin/FastEditor"
    ADDITIONAL_MODULES ${plugins_found}
    GENERATE_QT_CONF
)