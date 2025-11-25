"""Setup script for UAV Policy xApp with RMR support"""

from setuptools import setup, find_packages

setup(
    name="uav-policy-xapp",
    version="0.1.0",
    description="UAV Resource Allocation Policy xApp for O-RAN Near-RT RIC",
    author="O-RAN Research Team",
    packages=find_packages(where="src"),
    package_dir={"": "src"},
    python_requires=">=3.8",
    install_requires=[
        # Core dependencies
        "flask>=2.3.0",
        "werkzeug>=2.3.0",
        # O-RAN SC RMR dependencies
        "ricxappframe>=3.2.0",
        "rmr>=4.9.0",
        "mdclogpy>=1.1.3",
        "redis>=4.5.0",
    ],
    extras_require={
        "dev": [
            "pytest>=7.4.0",
            "pytest-cov>=4.1.0",
            "black>=23.7.0",
            "isort>=5.12.0",
            "flake8>=6.0.0",
        ],
    },
    entry_points={
        "console_scripts": [
            # REST API mode (development/debugging)
            "uav-policy-xapp=uav_policy.main:main",
            # RMR mode (production/O-RAN SC)
            "uav-policy-xapp-rmr=uav_policy.rmr_client:main",
        ],
    },
    classifiers=[
        "Development Status :: 3 - Alpha",
        "Intended Audience :: Telecommunications Industry",
        "License :: OSI Approved :: Apache Software License",
        "Programming Language :: Python :: 3",
        "Programming Language :: Python :: 3.8",
        "Programming Language :: Python :: 3.9",
        "Programming Language :: Python :: 3.10",
        "Programming Language :: Python :: 3.11",
        "Topic :: Communications",
        "Topic :: Scientific/Engineering",
    ],
)
