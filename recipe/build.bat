:: Start with bootstrap
call bootstrap.bat
if errorlevel 1 exit 1

:: Add "using mpi ;" to project config
echo &echo.      >> %SRC_DIR%\project-config.jam
echo import os ; >> %SRC_DIR%\project-config.jam
echo local LIBRARY_INC = [ os.environ LIBRARY_INC ] ; >> %SRC_DIR%\project-config.jam
echo local LIBRARY_LIB = [ os.environ LIBRARY_LIB ] ; >> %SRC_DIR%\project-config.jam
echo using mpi : : >> %SRC_DIR%\project-config.jam
echo   ^<include^>$(LIBRARY_INC) >> %SRC_DIR%\project-config.jam
echo   ^<library-path^>$(LIBRARY_LIB) >> %SRC_DIR%\project-config.jam
if "%mpi%"=="msmpi" echo   ^<find-shared-library^>msmpi >> %SRC_DIR%\project-config.jam
if "%mpi%"=="impi-devel" echo   ^<find-shared-library^>impi >> %SRC_DIR%\project-config.jam
echo ; >> %SRC_DIR%\project-config.jam

:: Build step
.\b2 install ^
    --build-dir=buildboost ^
    --prefix=%LIBRARY_PREFIX% ^
    toolset=msvc ^
    address-model=64 ^
    variant=release ^
    threading=multi ^
    link=shared ^
    install-dependencies=off ^
    -j%CPU_COUNT% ^
    --layout=system ^
    --with-mpi
if errorlevel 1 exit 1

:: Remove all headers as we only build Boost.MPI libraries.
rmdir /s /q %LIBRARY_INC%\boost

:: b2 installs DLLs into %LIBRARY_BIN% directly; move any that still land in %LIBRARY_LIB%.
if exist %LIBRARY_LIB%\boost*.dll (
    move %LIBRARY_LIB%\boost*.dll "%LIBRARY_BIN%"
    if errorlevel 1 exit 1
)
